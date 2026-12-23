const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { crc32, deflateSync, inflateSync } = require('node:zlib');
const { optimize, replace, writeCutterOutput } = require('./optimize.cjs');

function chunk(type, bytes) {
    const data = Buffer.from(bytes);
    const out = Buffer.alloc(data.length + 12);
    out.writeUInt32BE(data.length);
    out.write(type, 4);
    data.copy(out, 8);
    out.writeUInt32BE(crc32(out.subarray(4, -4)), out.length - 4);
    return out;
}

function fixture(indexed, filter = 4) {
    const width = indexed ? 15 : 2;
    const pixel = indexed ? [0x10] : [13, 17, 23, 0];
    const zero = pixel.map(() => 0);
    // Identical rows encoded once with each filter. Indexed rows have a padding bit.
    const rows = Buffer.from([
        0, ...pixel, ...pixel,
        1, ...pixel, ...zero,
        2, ...zero, ...zero,
        3, ...pixel.map(n => Math.ceil(n / 2)), ...zero,
        filter, ...zero, ...zero,
    ]);
    const prefix = Buffer.concat([
        Buffer.from('89504e470d0a1a0a', 'hex'),
        chunk('IHDR', [0, 0, 0, width, 0, 0, 0, 5, indexed ? 1 : 8, indexed ? 3 : 6, 0, 0, 0]),
        ...(indexed ? [chunk('PLTE', [0, 0, 0, 255, 0, 0]), chunk('tRNS', [0, 255])] : []),
    ]);
    const suffix = Buffer.concat([
        chunk('tEXt', `Description\0# BEGIN DMI\nversion = 4.0\n\twidth = ${width}\n\theight = 1\nstate = "test"\n\tdirs = 1\n\tframes = 5\n# END DMI\n`),
        chunk('IEND', []),
    ]);
    const stream = deflateSync(rows, { level: 0 });
    const input = Buffer.concat([prefix, chunk('IDAT', stream.subarray(0, 4)), chunk('IDAT', stream.subarray(4)), suffix]);
    return { input, prefix, suffix, rows, plain: Buffer.from(Array(5).fill([0, ...pixel, ...pixel]).flat()) };
}

for (const indexed of [false, true]) {
    test(indexed ? 'preserves packed indices and transparency' : 'preserves RGB under transparent pixels', () => {
        const { input, prefix, suffix, rows, plain } = fixture(indexed);
        const output = optimize(input);
        assert.ok(output.length < input.length);
        assert.deepEqual(output.subarray(0, prefix.length), prefix);
        assert.deepEqual(output.subarray(-suffix.length), suffix);
        const result = inflateSync(output.subarray(prefix.length + 8, -suffix.length - 4));
        assert.ok(result.equals(plain) || result.equals(rows));
        assert.equal(optimize(output), output);
    });
}

test('rejects corruption and invalid row filters', () => {
    const { input } = fixture(false);
    input[43] ^= 1;
    assert.throws(() => optimize(input), /corrupt IDAT/);
    assert.throws(() => optimize(fixture(false, 5).input), /Invalid PNG filter/);
});

test('removes all five filters without changing unequal neighbors', () => {
    const a = [10, 110, 20, 250], b = [25, 0, 70, 130];
    const rows = Buffer.from([
        0, ...a,
        1, 25, 231, 70, 60,
        2, 241, 110, 206, 120,
        3, 20, 189, 60, 226,
        4, 241, 110, 166, 180,
    ]);
    const input = Buffer.concat([
        fixture(false).input.subarray(0, 8),
        chunk('IHDR', [0, 0, 0, 4, 0, 0, 0, 5, 8, 0, 0, 0, 0]),
        chunk('IDAT', deflateSync(rows, { level: 0 })),
        chunk('IEND', []),
    ]);
    assert.deepEqual(inflateSync(optimize(input).subarray(41, -16)), Buffer.from([0, ...a, 0, ...b, 0, ...a, 0, ...b, 0, ...a]));
});

const indexed = fixture(true);
const header = indexed.prefix.subarray(0, 33);
const palette = indexed.prefix.subarray(33);
const stream = deflateSync(indexed.rows, { level: 0 });
const data = chunk('IDAT', stream);
const end = chunk('IEND', []);

function description(state) {
    const text = Buffer.from(`# BEGIN DMI\nversion = 4.0\n\twidth = 15\n\theight = 1\n${state}\n# END DMI\n`);
    return chunk('zTXt', Buffer.concat([Buffer.from('Description\0\0'), deflateSync(text)]));
}

test('preserves an international DMI description', () => {
    const description = Buffer.from('# BEGIN DMI\nversion = 4.0\n\twidth = 15\n\theight = 1\nstate = "café"\n# END DMI\n');
    for (const compressed of [false, true]) {
        const text = chunk('iTXt', Buffer.concat([
            Buffer.from('Description\0'), Buffer.from([Number(compressed), 0]), Buffer.from('fr\0Description\0'),
            compressed ? deflateSync(description) : description,
        ]));
        const result = optimize(Buffer.concat([header, palette, data, text, end]));
        assert.ok(result.includes(text));
    }
});

for (const [name, parts, message] of [
    ['duplicate header', [header.subarray(8), palette, data], /header/],
    ['duplicate end', [palette, data, end], /IEND/],
    ['missing palette', [data], /palette/],
    ['late palette', [data, palette], /palette/],
    ['trailing compressed data', [palette, chunk('IDAT', Buffer.concat([stream, stream]))], /trailing/i],
    ['unreadable description', [palette, data, chunk('zTXt', 'Description\0\0bad')], /Description/],
    ['incomplete description', [palette, data, chunk('tEXt', 'Description\0# BEGIN DMI\nversion = 4.0\n')], /Description/],
    ['invalid state name', [palette, data, description('state = unquoted')], /Description/],
    ['invalid directions', [palette, data, description('state = ""\n\tdirs = 3')], /Description/],
    ['frames outside the image', [palette, data, description('state = ""\n\tframes = 6')], /Description/],
    ['invalid palette transparency', [palette, chunk('tRNS', [1, 2, 3]), data], /transparency/],
    ['unknown critical chunk', [palette, chunk('ABCD', []), data], /critical/],
]) {
    test(`rejects ${name}`, () => assert.throws(() => optimize(Buffer.concat([header, ...parts, end])), message));
}

function workspace(t) {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'dmi-test-'));
    t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
    return dir;
}

function run(cwd, ...args) {
    return spawnSync(process.execPath, [require.resolve('./optimize.cjs'), ...args], { cwd, encoding: 'utf8' });
}

const padded = Buffer.concat([header, palette, ...Array(24).fill(chunk('IDAT', [])), data, indexed.suffix]);

test('skips previews and reviewed sheets in directory scans, explicit writes, and cutter output', t => {
    const dir = workspace(t);
    assert.equal(spawnSync('git', ['init', '-q'], { cwd: dir }).status, 0);
    const icons = path.join(dir, 'icons', 'obj', 'fluff');
    const protectedFiles = [
        path.join(icons, 'map_previews.dmi'),
        path.join(icons, 'MAP_PREVIEWS_TEMPLATE.DMI'),
        path.join(dir, 'icons', 'map_icons', 'objects.dmi'),
        path.join(dir, 'icons', 'map_icons', 'clothing', 'head', 'beret.dmi'),
        path.join(dir, 'tmp', 'greyscale_previews.dmi'),
        path.join(dir, 'modular_aphelion', 'modules', 'bulge', 'icons', 'templates', 'printed_patches.dmi'),
        path.join(dir, 'modular_aphelion', 'modules', 'bulge', 'icons', 'templates', 'new_sheet.dmi'),
    ];
    const other = path.join(icons, 'map_previews_extra.dmi');
    for (const file of protectedFiles) {
        fs.mkdirSync(path.dirname(file), { recursive: true });
        fs.writeFileSync(file, padded);
    }
    fs.writeFileSync(other, padded);
    assert.match(run(dir, '.', '--write').stdout, /Updated 1\/1 files/);
    assert.match(run(dir, ...protectedFiles, '--write').stdout, /Updated 0\/0 files/);
    for (const file of protectedFiles) {
        writeCutterOutput(file, indexed.input);
        assert.deepEqual(fs.readFileSync(file), padded);
    }
    assert.deepEqual(fs.readFileSync(other), optimize(padded));
});

test('keeps identical recuts, matching compressed DMIs, and unmodified PNG output', t => {
    const dir = workspace(t);
    const file = path.join(dir, 'icon.dmi');
    fs.writeFileSync(file, padded);
    writeCutterOutput(file, padded);
    assert.deepEqual(fs.readFileSync(file), padded);
    const previous = Buffer.concat([header, palette, data, indexed.suffix]);
    assert.ok(previous.length > optimize(padded).length);
    fs.writeFileSync(file, previous);
    writeCutterOutput(file, padded);
    assert.deepEqual(fs.readFileSync(file), previous);
    const png = path.join(dir, 'icon.png');
    writeCutterOutput(png, padded);
    assert.deepEqual(fs.readFileSync(png), padded);
});

test('recuts missing, broken, or stale DMIs when metadata or pixels change', t => {
    const file = path.join(workspace(t), 'icon.dmi');
    const changed = Buffer.from(indexed.rows);
    changed[1] ^= 1;
    for (const old of [
        undefined,
        Buffer.from('broken'),
        Buffer.concat([header, palette, data, description('state = "old"'), end]),
        Buffer.concat([header, palette, chunk('IDAT', deflateSync(changed)), indexed.suffix]),
    ]) {
        if (old) fs.writeFileSync(file, old);
        writeCutterOutput(file, padded);
        assert.deepEqual(fs.readFileSync(file), optimize(padded));
    }
});

test('counts errors once and preserves failed files during a partial write', t => {
    const dir = workspace(t);
    fs.writeFileSync(path.join(dir, 'icon.dmi'), indexed.input);
    fs.writeFileSync(path.join(dir, 'bad.dmi'), 'broken');
    const result = run(dir, 'bad.dmi', 'icon.dmi', 'bad.dmi', '--write');
    assert.equal(result.status, 1);
    assert.match(result.stdout, /Updated 1\/2 files/);
    assert.match(result.stderr, /bad\.dmi: Invalid PNG signature/);
    assert.equal(fs.readFileSync(path.join(dir, 'bad.dmi'), 'utf8'), 'broken');
    assert.deepEqual(fs.readFileSync(path.join(dir, 'icon.dmi')), optimize(indexed.input));
    assert.deepEqual(fs.readdirSync(dir).sort(), ['bad.dmi', 'icon.dmi']);
});

test('reports a missing file without printing the local directory', t => {
    const dir = workspace(t);
    const result = run(dir, path.join(dir, 'missing.dmi'));
    assert.equal(result.status, 1);
    assert.ok(!result.stderr.includes(dir));
    assert.match(result.stderr, /missing\.dmi/);
    assert.match(result.stderr, /ENOENT/);
});

for (const when of ['before', 'after']) {
    test(`keeps a concurrent save ${when} moving the original`, t => {
        const dir = workspace(t);
        const file = path.join(dir, 'icon.dmi');
        fs.writeFileSync(file, indexed.input);
        const rename = fs.renameSync;
        t.mock.method(fs, 'renameSync', (from, to) => {
            if (when === 'before') fs.writeFileSync(file, 'editor save');
            rename(from, to);
            if (when === 'after') fs.writeFileSync(file, 'editor save');
        }, { times: 1 });
        assert.throws(() => replace(file, indexed.input, optimize(indexed.input), 0o600), /changed/i);
        assert.equal(fs.readFileSync(file, 'utf8'), 'editor save');
        if (when === 'after') {
            const backup = fs.readdirSync(dir).find(name => name.endsWith('.bak'));
            assert.deepEqual(fs.readFileSync(path.join(dir, backup)), indexed.input);
        }
    });
}

test('keeps a save through an open file handle during replacement', t => {
    const dir = workspace(t);
    const file = path.join(dir, 'icon.dmi');
    fs.writeFileSync(file, indexed.input);
    const handle = fs.openSync(file, 'r+');
    const link = fs.linkSync;
    t.mock.method(fs, 'linkSync', (from, to) => {
        if (to === file) fs.writeSync(handle, 'editor');
        link(from, to);
    });
    try {
        assert.throws(() => replace(file, indexed.input, optimize(indexed.input), 0o600), /changed/i);
    } finally {
        fs.closeSync(handle);
    }
    const saved = fs.readdirSync(dir).some(name => fs.readFileSync(path.join(dir, name)).toString('ascii', 0, 6) === 'editor');
    assert.ok(saved);
});

test('restores the original if publishing fails', t => {
    const dir = workspace(t);
    const file = path.join(dir, 'icon.dmi');
    fs.writeFileSync(file, indexed.input);
    const link = fs.linkSync;
    t.mock.method(fs, 'linkSync', (from, to) => {
        if (to === file && from.endsWith('.tmp')) throw Error('Write failed');
        link(from, to);
    });
    assert.throws(() => replace(file, indexed.input, optimize(indexed.input), 0o600), /Write failed/);
    assert.deepEqual(fs.readFileSync(file), indexed.input);
    assert.deepEqual(fs.readdirSync(dir), ['icon.dmi']);
});

test('leaves the original in place on file systems without hard links', t => {
    const dir = workspace(t);
    const file = path.join(dir, 'icon.dmi');
    fs.writeFileSync(file, indexed.input);
    t.mock.method(fs, 'linkSync', () => { throw Error('No hard links'); });
    assert.throws(() => replace(file, indexed.input, optimize(indexed.input), 0o600), /No hard links/);
    assert.deepEqual(fs.readFileSync(file), indexed.input);
    assert.deepEqual(fs.readdirSync(dir), ['icon.dmi']);
});

test('directory scans skip small savings but an explicit file can still use them', t => {
    const dir = workspace(t);
    const init = spawnSync('git', ['init', '-q'], { cwd: dir });
    assert.equal(init.status, 0);
    fs.writeFileSync(path.join(dir, 'small.dmi'), indexed.input);
    const preview = run(dir, '.');
    assert.equal(preview.status, 0);
    assert.match(preview.stdout, /Would update 0\/1 files/);
    assert.match(run(dir, 'small.dmi').stdout, /Would update 1\/1 files/);
});
