use anyhow::{ensure, Context, Result};
use ogg::reading::{BasePacketReader, PageParser};
use ogg::{Packet, PacketWriteEndInfo, PacketWriter};
use optivorbis::{VorbisOptimizer, VorbisOptimizerSettings, VorbisVendorStringAction};
use std::io::Read;

pub enum Outcome {
    Smaller(Vec<u8>),
    Unchanged,
    Skipped(&'static str),
}

// Read exact pages. A resynchronizing reader could silently discard junk or another stream.
fn packets(mut data: &[u8]) -> Result<Vec<Packet>> {
    let mut reader = BasePacketReader::new();
    let mut packets = Vec::new();
    let mut serial = None;
    let mut sequence = 0u32;
    while !data.is_empty() {
        let mut header = [0; 27];
        data.read_exact(&mut header)?;
        ensure!(&header[..4] == b"OggS", "invalid Ogg capture pattern");
        let flags = header[5];
        ensure!(
            flags & !7 == 0 && (flags & 2 != 0) == serial.is_none(),
            "unexpected stream header"
        );
        let id: [u8; 4] = header[14..18].try_into().unwrap();
        ensure!(*serial.get_or_insert(id) == id, "interleaved streams");
        ensure!(
            header[18..22] == sequence.to_le_bytes(),
            "missing or unordered page"
        );
        sequence = sequence.wrapping_add(1);

        let (mut page, segments) = PageParser::new(header)?;
        let mut lacing = vec![0; segments];
        data.read_exact(&mut lacing)?;
        ensure!(segments > 0, "empty Ogg page");
        if flags & 4 != 0 {
            ensure!(lacing.last() != Some(&255), "incomplete final packet");
        }
        let mut body = vec![0; page.parse_segments(lacing)];
        data.read_exact(&mut body)?;
        ensure!(
            (flags & 4 != 0) == data.is_empty(),
            "missing end or trailing data"
        );
        reader.push_page(page.parse_packet_data(body)?)?;
        while let Some(packet) = reader.read_packet() {
            packets.push(packet);
        }
    }
    Ok(packets)
}

pub fn optimize(input: &[u8]) -> Result<Outcome> {
    if !input.starts_with(b"OggS") {
        return Ok(Outcome::Skipped("not Ogg"));
    }
    let source = packets(input)?;
    let first = source.first().context("missing identification header")?;
    if !first.data.starts_with(b"\x01vorbis") {
        return Ok(Outcome::Skipped("not Vorbis"));
    }
    ensure!(source.len() >= 4, "missing Vorbis audio");
    let mut settings = VorbisOptimizerSettings::default();
    settings.vendor_string_action = VorbisVendorStringAction::Copy;
    let mut optimizer = VorbisOptimizer::new(&settings, &first.data)?;
    for packet in &source[1..] {
        optimizer.analyze_packet(&packet.data)?;
    }

    // Combining audio pages can change the last samples a player trims on short clips.
    let mut writer = PacketWriter::new(Vec::with_capacity(input.len()));
    for (index, packet) in source.iter().enumerate() {
        let end = if packet.last_in_stream() {
            PacketWriteEndInfo::EndStream
        } else if packet.last_in_page() {
            PacketWriteEndInfo::EndPage
        } else {
            PacketWriteEndInfo::NormalPacket
        };
        let (optimized, _) = optimizer
            .optimize_packet(packet.data.as_slice())?
            .context("optimization would drop a packet")?;
        // Retain the original identification and comment packets, including padding.
        let bytes = if index < 2 {
            packet.data.as_slice().into()
        } else {
            optimized
        };
        writer.write_packet(bytes, packet.stream_serial(), end, packet.absgp_page())?;
    }
    let output = writer.into_inner();
    if output.len() >= input.len() {
        return Ok(Outcome::Unchanged);
    }
    verify(&source, output)
}

pub(super) fn verify(source: &[Packet], output: Vec<u8>) -> Result<Outcome> {
    let result = packets(&output)?;
    ensure!(source.len() == result.len(), "packet count changed");
    ensure!(
        source[0].data == result[0].data && source[1].data == result[1].data,
        "headers changed"
    );
    // Even in a smaller file, a single packet can grow enough to split a full page.
    if source
        .iter()
        .zip(&result)
        .any(|(a, b)| a.last_in_page() != b.last_in_page() || a.absgp_page() != b.absgp_page())
    {
        return Ok(Outcome::Skipped("would change packet timing"));
    }
    Ok(Outcome::Smaller(output))
}
