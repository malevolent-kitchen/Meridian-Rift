use super::*;
use ogg::{Packet, PacketReader, PacketWriteEndInfo, PacketWriter};
use std::io::Cursor;
use tempfile::tempdir;
use vorbis::Outcome;

fn read(data: &[u8]) -> Vec<Packet> {
    let mut reader = PacketReader::new(Cursor::new(data));
    std::iter::from_fn(|| reader.read_packet().unwrap()).collect()
}

// Extra padding gives the optimizer work even when the repository clip is already small.
fn fixture(extra_page: bool) -> Vec<u8> {
    let mut writer = PacketWriter::new(Vec::new());
    let mut packets = read(include_bytes!("../../../sound/items/click.ogg"));
    let mut comments = b"\x03vorbis\x04\0\0\0test\x02\0\0\0".to_vec();
    for tag in ["ARTIST=One", "artist=Two"] {
        comments.extend((tag.len() as u32).to_le_bytes());
        comments.extend(tag.as_bytes());
    }
    comments.extend([1, 0, 0]);
    packets[1].data = comments;
    for (index, mut packet) in packets.into_iter().enumerate() {
        let end = if packet.last_in_stream() {
            packet.data.extend([0; 512]);
            PacketWriteEndInfo::EndStream
        } else if packet.last_in_page() || (extra_page && index == 3) {
            PacketWriteEndInfo::EndPage
        } else {
            PacketWriteEndInfo::NormalPacket
        };
        let position = packet.absgp_page();
        writer.write_packet(packet.data, 77, end, position).unwrap();
    }
    writer.into_inner()
}

#[test]
fn preserves_headers_duplicates_timing_and_serial() {
    let input = fixture(false);
    let Outcome::Smaller(output) = vorbis::optimize(&input).unwrap() else {
        panic!("expected smaller output");
    };
    let (source, result) = (read(&input), read(&output));
    assert!(output.len() < input.len());
    assert_eq!(source.len(), result.len());
    for (i, (a, b)) in source.iter().zip(result).enumerate() {
        assert_eq!(a.stream_serial(), b.stream_serial());
        assert_eq!(a.last_in_page(), b.last_in_page());
        assert_eq!(a.absgp_page(), b.absgp_page());
        if i < 2 {
            assert_eq!(a.data, b.data);
        }
    }
    assert!(matches!(
        vorbis::optimize(&output).unwrap(),
        Outcome::Unchanged
    ));
}

#[test]
fn rejects_a_new_page_boundary_even_when_the_packets_match() {
    let source = read(&fixture(false));
    assert!(matches!(
        vorbis::verify(&source, fixture(true)).unwrap(),
        Outcome::Skipped(_)
    ));
}

#[test]
fn rejects_corruption_truncation_and_chaining() {
    let input = fixture(false);
    let mut damaged = input.clone();
    *damaged.last_mut().unwrap() ^= 1;
    assert!(vorbis::optimize(&damaged).is_err());
    assert!(vorbis::optimize(&input[..input.len() - 1]).is_err());
    assert!(vorbis::optimize(&[input.as_slice(), b"junk"].concat()).is_err());
    assert!(vorbis::optimize(&input.repeat(2)).is_err());
}

#[test]
fn skips_other_codecs() {
    let mut writer = PacketWriter::new(Vec::new());
    writer
        .write_packet(&b"OpusHead"[..], 1, PacketWriteEndInfo::EndStream, 0)
        .unwrap();
    for input in [writer.into_inner(), b"RIFF".to_vec()] {
        assert!(matches!(
            vorbis::optimize(&input).unwrap(),
            Outcome::Skipped(_)
        ));
    }
}

#[test]
fn preview_does_not_write_and_write_converges() {
    let dir = tempdir().unwrap();
    let file = dir.path().canonicalize().unwrap().join("a sound.OGG");
    let original = fixture(false);
    fs::write(&file, &original).unwrap();
    let preview = process(&file, false).unwrap();
    assert!(preview.saved > 0);
    assert_eq!(fs::read(&file).unwrap(), original);
    assert_eq!(process(&file, true).unwrap().saved, preview.saved);
    assert_eq!(process(&file, true).unwrap().saved, 0);
    assert_eq!(dir.path().read_dir().unwrap().count(), 1);
}

#[test]
fn concurrent_save_is_restored() {
    let dir = tempdir().unwrap();
    let file = dir.path().join("edit.ogg");
    fs::write(&file, b"editor's copy").unwrap();
    let permissions = file.metadata().unwrap().permissions();
    assert!(replace(&file, b"old", b"new", permissions).is_err());
    assert_eq!(fs::read(file).unwrap(), b"editor's copy");
    assert_eq!(dir.path().read_dir().unwrap().count(), 1);
}

#[test]
fn git_selection_honors_staged_unstaged_new_ignored_and_deleted_paths() {
    let dir = tempdir().unwrap();
    let root = dir.path().canonicalize().unwrap();
    let run = |args: &[&str]| git(&root, args).unwrap();
    run(&["init", "-q"]);
    fs::write(root.join(".gitignore"), "ignore.ogg\n").unwrap();
    for name in ["base.ogg", "staged.ogg", "edited.ogg", "gone.ogg"] {
        fs::write(root.join(name), b"first").unwrap();
    }
    run(&["add", "."]);
    run(&[
        "-c",
        "user.name=Test",
        "-c",
        "user.email=test@example.invalid",
        "-c",
        "commit.gpgsign=false",
        "commit",
        "-qm",
        "fixture",
    ]);
    fs::write(root.join("staged.ogg"), b"second").unwrap();
    run(&["add", "staged.ogg"]);
    for name in ["edited.ogg", "new sound.OGG", "ignore.ogg", "other.wav"] {
        fs::write(root.join(name), b"second").unwrap();
    }
    fs::remove_file(root.join("gone.ogg")).unwrap();
    let mut selected = BTreeSet::new();
    discover(&root, true, &mut selected).unwrap();
    let mut expected = BTreeSet::from([
        root.join("edited.ogg"),
        root.join("new sound.OGG"),
        root.join("staged.ogg"),
    ]);
    assert_eq!(selected, expected);
    expected.insert(root.join("base.ogg"));
    let directory = root.to_string_lossy().into_owned();
    let direct = root.join("base.ogg").to_string_lossy().into_owned();
    assert_eq!(select(&[directory, direct]).unwrap(), expected);
    let ignored = root.join("ignore.ogg");
    assert_eq!(
        select(&[ignored.to_string_lossy().into_owned()]).unwrap(),
        BTreeSet::from([ignored])
    );
}
