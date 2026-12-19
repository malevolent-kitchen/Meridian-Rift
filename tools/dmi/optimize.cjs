#!/usr/bin/env node
// Losslessly repack PNG image data without reserializing DMI states or palettes.
const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { randomUUID } = require('node:crypto');
const { crc32, deflateSync, inflateSync } = require('node:zlib');

const signature = Buffer.from('89504e470d0a1a0a', 'hex');
const descriptionKey = Buffer.from('Description\0');
const root = path.resolve(__dirname, '../..');
const bulkSavings = 256;

// The map preview checks and the reviewed bulge manifest compare whole-file hashes.
function isProtectedDmi(file) {
    const name = path.resolve(file).replaceAll('\\', '/').toLowerCase();
    if (!name.endsWith('.dmi')) return false;
    return name.includes('/icons/map_icons/')
        || name.includes('/modular_aphelion/modules/bulge/icons/templates/')
        || /\/(?:map_previews(?:_template)?|greyscale_previews)\.dmi$/.test(name);
}

function inflate(data, maxOutputLength) {
    const { buffer, engine } = inflateSync(data, { info: true, maxOutputLength });
    if (engine.bytesWritten !== data.length) throw Error('Trailing compressed data');
    return buffer;
}

function readDescription(type, bytes) {
    if (type === 'tEXt') return bytes;
    let start = 1;
    if (type === 'iTXt') {
        const languageEnd = bytes.indexOf(0, 2);
        const translationEnd = bytes.indexOf(0, languageEnd + 1);
        if (bytes[0] > 1 || bytes[1] !== 0 || languageEnd < 0 || translationEnd < 0) {
            throw Error('Invalid iTXt Description');
        }
        start = translationEnd + 1;
        if (!bytes[0]) return bytes.subarray(start);
    } else if (bytes[0] !== 0) {
        throw Error('Invalid Description compression');
    }
    try {
        return inflate(bytes.subarray(start), 1024 * 1024);
    } catch {
        throw Error('Invalid compressed Description');
    }
}

const stateFields = new Map([
    ['dirs', /^[148]$/],
    ['frames', /^[1-9]\d*$/],
    ['loop', /^\d+$/],
    ['movement', /^[01]$/],
    ['rewind', /^[01]$/],
    ['hotspot', /^-?\d+,\s*-?\d+,\s*\d+$/],
]);

function checkDescription(text, png) {
    const [begin, version, ...lines] = text.toString('latin1').trimEnd().split(/\r?\n/);
    const invalid = () => { throw Error('Invalid DMI Description'); };
    if (begin !== '# BEGIN DMI' || version !== 'version = 4.0' || lines.pop() !== '# END DMI') invalid();

    let width = 32, height = 32, tiles = 0, dirs = 0, frames = 1;
    for (const line of lines) {
        const field = /^\s*(\w+) = (.+)$/.exec(line);
        if (!field) invalid();
        const [, key, value] = field;
        if (key === 'state') {
            if (value !== 'null' && !/^".*"$/.test(value)) invalid();
            tiles += dirs * frames;
            dirs = frames = 1;
        } else if (key === 'width' || key === 'height') {
            if (dirs || !/^[1-9]\d*$/.test(value)) invalid();
            if (key === 'width') width = Number(value);
            else height = Number(value);
        } else if (key === 'delay') {
            if (!dirs || value.split(',').some(n => !n.trim() || !Number.isFinite(Number(n)))) invalid();
        } else {
            if (!dirs || !stateFields.get(key)?.test(value)) invalid();
            if (key === 'dirs') dirs = Number(value);
            if (key === 'frames') frames = Number(value);
        }
    }
    const capacity = Math.floor(png.readUInt32BE(16) / width) * Math.floor(png.readUInt32BE(20) / height);
    if (!dirs || tiles + dirs * frames > capacity) invalid();
}

function parse(png) {
    if (!png.subarray(0, 8).equals(signature)) throw Error('Invalid PNG signature');
    const blocks = [];
    let start, end;
    let palette = 0, transparency = false, description = false;
    const color = png[25];
    for (let i = 8; i < png.length;) {
        if (png.length - i < 12) throw Error('Truncated PNG chunk');
        const length = png.readUInt32BE(i);
        const next = i + length + 12;
        const type = png.toString('latin1', i + 4, i + 8);
        if (!/^[a-zA-Z]{4}$/.test(type)) throw Error('Invalid PNG chunk type');
        if (next > png.length || crc32(png.subarray(i + 4, next - 4)) !== png.readUInt32BE(next - 4)) {
            throw Error(`Truncated or corrupt ${type}`);
        }
        if (i === 8 && (type !== 'IHDR' || length !== 13)) throw Error('Bad PNG header');
        if (type === 'IHDR' && i !== 8) throw Error('Duplicate PNG header');
        if (/^[A-Z]/.test(type) && !['IHDR', 'PLTE', 'IDAT', 'IEND'].includes(type)) {
            throw Error('Unsupported critical PNG chunk');
        }
        if (type === 'PLTE') {
            if (palette || transparency || blocks.length || !length || length % 3 || length > 768
                || color === 0 || color === 4 || (color === 3 && length / 3 > 2 ** png[24])) {
                throw Error('Invalid PNG palette');
            }
            palette = length / 3;
        }
        if (type === 'tRNS') {
            const valid = color === 3 ? length > 0 && length <= palette
                : (color === 0 && length === 2) || (color === 2 && length === 6);
            if (transparency || blocks.length || !valid) throw Error('Invalid PNG transparency');
            transparency = true;
        }
        const payload = png.subarray(i + 8, next - 4);
        if (['tEXt', 'zTXt', 'iTXt'].includes(type) && payload.subarray(0, descriptionKey.length).equals(descriptionKey)) {
            if (description) throw Error('Duplicate DMI Description');
            checkDescription(readDescription(type, payload.subarray(descriptionKey.length)), png);
            description = true;
        }
        if (type === 'acTL') throw Error('APNG is unsupported');
        if (type === 'IDAT') {
            if (color === 3 && !palette) throw Error('Missing PNG palette');
            if (end !== undefined && end !== i) throw Error('Nonconsecutive IDAT chunks');
            start ??= i;
            end = next;
            blocks.push(payload);
        }
        if (type === 'IEND') {
            if (next !== png.length || length || !blocks.length) throw Error('Invalid IEND or missing IDAT');
            return { prefix: png.subarray(0, start), data: Buffer.concat(blocks), suffix: png.subarray(end) };
        }
        i = next;
    }
    throw Error('Missing IDAT or IEND');
}

// Undo PNG row filters on the stored bytes, including palette indices and invisible RGB.
function unfilter(rows, stride, bpp) {
    const plain = Buffer.from(rows);
    for (let y = 0; y < rows.length; y += stride) {
        const filter = rows[y];
        if (!filter) continue;
        if (filter > 4) throw Error('Invalid PNG filter');
        plain[y] = 0;
        for (let i = y + 1; i < y + stride; i++) {
            const a = i > y + bpp ? plain[i - bpp] : 0;
            const b = y ? plain[i - stride] : 0;
            if (filter === 1) plain[i] += a;
            else if (filter === 2) plain[i] += b;
            else if (filter === 3) plain[i] += (a + b) >> 1;
            else {
                // Paeth predictor. Ties favor left, then above, then upper left.
                const c = y && i > y + bpp ? plain[i - stride - bpp] : 0;
                const pa = Math.abs(b - c), pb = Math.abs(a - c), pc = Math.abs(a + b - 2 * c);
                plain[i] += pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
            }
        }
    }
    return plain;
}

// Reapply the source filters to the candidate independently of the decoder.
function matchesRows(rows, candidate, stride, bpp) {
    if (candidate.equals(rows)) return true;
    if (candidate.length !== rows.length) return false;
    let above = Buffer.alloc(stride - 1);
    for (let y = 0; y < rows.length; y += stride) {
        if (candidate[y] !== 0) return false;
        const row = candidate.subarray(y + 1, y + stride);
        for (let x = 0; x < row.length; x++) {
            const left = row[x - bpp] ?? 0;
            const up = above[x];
            let prediction = 0;
            switch (rows[y]) {
                case 1: prediction = left; break;
                case 2: prediction = up; break;
                case 3: prediction = Math.floor((left + up) / 2); break;
                case 4: {
                    const corner = above[x - bpp] ?? 0;
                    const p = left + up - corner;
                    prediction = left;
                    if (Math.abs(p - up) < Math.abs(p - prediction)) prediction = up;
                    if (Math.abs(p - corner) < Math.abs(p - prediction)) prediction = corner;
                }
            }
            if (((row[x] - prediction) & 255) !== rows[y + x + 1]) return false;
        }
        above = row;
    }
    return true;
}

function optimize(png, minSavings = 1, previous) {
    const { prefix, data, suffix } = parse(png);
    const width = png.readUInt32BE(16), height = png.readUInt32BE(20);
    const depth = png[24], type = png[25];
    const channels = [1, 0, 3, 1, 2, 0, 4][type];
    if (!channels || ![1, 2, 4, 8, 16].includes(depth) || (channels > 1 && depth < 8)
        || (type === 3 && depth === 16) || png[26] || png[27] || png[28]) {
        throw Error('Unsupported PNG format or interlacing');
    }
    const bits = depth * channels;
    const bpp = Math.ceil(bits / 8);
    const stride = 1 + Math.ceil(width * bits / 8);
    const size = stride * height;
    if (!width || !height || size > 256 * 1024 * 1024) throw Error('Unsupported image dimensions');
    const rows = inflate(data, size);
    if (rows.length !== size) throw Error('Unexpected image data length');
    const plain = unfilter(rows, stride, bpp);

    function matches(candidate) {
        const check = parse(candidate);
        return check.prefix.equals(prefix) && check.suffix.equals(suffix)
            && matchesRows(rows, inflate(check.data, size), stride, bpp);
    }

    // Bun and Node can compress identical pixels differently. Keep a verified smaller recut.
    if (previous && previous.length < png.length) {
        try {
            if (matches(previous)) return previous;
        } catch {
            // A damaged output can be rebuilt from the cutter source.
        }
    }

    // Pixel art often compresses better without filters. Keep the original as a candidate too.
    let best = data;
    for (const input of rows.equals(plain) ? [rows] : [rows, plain]) {
        const compressed = deflateSync(input, { level: 9 });
        if (compressed.length < best.length) best = compressed;
    }
    if (png.length - (prefix.length + 12 + best.length + suffix.length) < minSavings) return png;
    const chunk = Buffer.alloc(best.length + 12);
    chunk.writeUInt32BE(best.length);
    chunk.write('IDAT', 4);
    best.copy(chunk, 8);
    chunk.writeUInt32BE(crc32(chunk.subarray(4, -4)), chunk.length - 4);
    const result = Buffer.concat([prefix, chunk, suffix]);
    if (!matches(result)) throw Error('Verification failed');
    return result;
}

function writeCutterOutput(file, data) {
    if (isProtectedDmi(file)) return;
    const stat = fs.lstatSync(file, { throwIfNoEntry: false });
    if (stat && !stat.isFile()) throw Error('Expected a regular file');
    const previous = stat && fs.readFileSync(file);
    if (previous?.equals(data)) return;
    const result = /\.dmi$/i.test(file) ? optimize(data, bulkSavings, previous) : data;
    if (!previous) fs.writeFileSync(file, result, { flag: 'wx' });
    else if (!previous.equals(result)) replace(file, previous, result, stat.mode);
}

function replace(file, original, result, mode) {
    const base = `${file}.${randomUUID()}`;
    const temp = `${base}.tmp`;
    const backup = `${base}.bak`;
    const changed = () => !fs.lstatSync(backup).isFile() || !fs.readFileSync(backup).equals(original);
    let moved = false, removeBackup = false;
    try {
        fs.writeFileSync(temp, result, { flag: 'wx', mode, flush: true });
        // Test hard link support before moving the original. A link never replaces a concurrent save.
        fs.linkSync(temp, backup);
        removeBackup = true;
        fs.renameSync(file, backup);
        moved = true;
        if (changed()) throw Error('File changed during optimization');
        fs.linkSync(temp, file);
        // An editor can still write through an open handle to the moved original.
        if (changed()) throw Error('File changed during replacement');
    } catch (error) {
        if (moved) {
            try {
                fs.linkSync(backup, file);
            } catch {
                removeBackup = false;
                throw Error(`File changed or could not be restored. Original kept as ${path.basename(backup)}`);
            }
        }
        throw error;
    } finally {
        if (removeBackup) fs.unlinkSync(backup);
        fs.rmSync(temp, { force: true });
    }
}

function gitFiles(cwd, changed) {
    const list = (...args) => {
        try {
            return execFileSync('git', [...args, '-z', '--', ':(icase)*.dmi'], {
                cwd, encoding: 'utf8', maxBuffer: 16 * 1024 * 1024, stdio: 'pipe',
            }).split('\0').filter(Boolean);
        } catch {
            throw Error('Git could not list DMI files. Run this command in a Git repository.');
        }
    };
    const paths = list('ls-files', '--others', '--exclude-standard');
    paths.push(...(changed ? list('diff', '--name-only', '--diff-filter=d', 'HEAD') : list('ls-files')));
    return paths.map(file => path.resolve(cwd, file)).filter(file => fs.existsSync(file));
}

function displayName(file) {
    const relative = path.relative(process.cwd(), file);
    return path.isAbsolute(relative) || relative.startsWith(`..${path.sep}`) ? path.basename(file) : relative;
}

function message(error) {
    return error.syscall ? error.code : error.message;
}

function main(args) {
    if (!crc32) throw Error('Use Node.js 22.2 or newer for built-in CRC validation.');
    const write = args.includes('--write');
    const targets = args.filter(arg => arg !== '--write');
    const usage = 'Usage: node tools/dmi/optimize.cjs [--write] (--changed | --all | FILE_OR_DIRECTORY...)';
    if (targets.includes('--help')) return console.log(usage);
    const scope = targets[0];
    const files = new Map();
    function addFile(file, minSavings) {
        if (isProtectedDmi(file)) return;
        files.set(file, Math.min(files.get(file) ?? minSavings, minSavings));
    }
    function addDirectory(dir, changed = false) {
        for (const file of gitFiles(dir, changed)) {
            addFile(file, changed ? 1 : bulkSavings);
        }
    }
    if (targets.length === 1 && ['--all', '--changed'].includes(scope)) {
        addDirectory(root, scope === '--changed');
    } else {
        if (!targets.length || targets.some(arg => arg.startsWith('-'))) throw Error(usage);
        for (const target of targets) {
            if (fs.lstatSync(target, { throwIfNoEntry: false })?.isDirectory()) addDirectory(target);
            else addFile(path.resolve(target), 1);
        }
    }

    let total = 0, saved = 0, changed = 0, errors = 0;
    for (const [file, minSavings] of files) {
        const name = displayName(file);
        try {
            const stat = fs.lstatSync(file);
            if (!stat.isFile() || !/\.dmi$/i.test(file)) throw Error('Expected a regular .dmi file');
            const original = fs.readFileSync(file);
            const result = optimize(original, minSavings);
            const delta = original.length - result.length;
            if (delta && write) replace(file, original, result, stat.mode);
            if (delta) {
                console.log(`${delta} bytes\t${name}`);
                changed++;
                saved += delta;
            }
            total += original.length;
        } catch (error) {
            console.error(`${name}: ${message(error)}`);
            errors++;
        }
    }
    const percent = total ? (100 * saved / total).toFixed(2) : 0;
    const status = write ? 'Updated' : 'Would update';
    console.log(`${status} ${changed}/${files.size} files, saving ${saved} of ${total} bytes (${percent}%). ${errors} error${errors === 1 ? '' : 's'}.`);
    if (errors) process.exitCode = 1;
}

if (require.main === module) {
    try {
        main(process.argv.slice(2));
    } catch (error) {
        console.error(message(error));
        process.exitCode = 1;
    }
}
module.exports = { isProtectedDmi, optimize, replace, writeCutterOutput };
