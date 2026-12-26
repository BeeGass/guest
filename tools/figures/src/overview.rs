//! The host as a house: guests have rooms of their own, and one of them has just left.

use crate::svg::{Font, Line, Picture, Theme};

pub fn draw(theme: &'static Theme) -> String {
    let about = "Files go from your machine to a host. The host is a house. Each guest has a room \
                 and a disk of its own above a shared base that nobody can change. The host's own \
                 files, services and accounts are behind a wall. Guests reach the internet, but \
                 not the network at home. Output, ports and edits come back. Of a guest that has \
                 left, nothing is there.";
    let mut picture = Picture::new(theme, (880, 400), "How guest will work", about);
    your_machine(&mut picture);
    house(&mut picture);
    world(&mut picture);
    picture.finish()
}

fn your_machine(picture: &mut Picture) {
    let theme = picture.theme;
    let (ink, quiet) = (Font::new(13.0, theme.ink), Font::new(12.0, theme.quiet));
    let edge = Line::new(theme.edge, 1.5);
    picture.block((38.0, 128.0), (152.0, 98.0), 8.0, theme.still);
    picture.frame((38.0, 128.0), (152.0, 98.0), 8.0, &edge);
    let code = Font::new(12.0, theme.ink).mono();
    picture.text((52.0, 158.0), "$ guest pi5 \\", code);
    picture.text((66.0, 175.0), "-- cargo test", code);
    picture.text((52.0, 201.0), "pi5", code);
    picture.text((88.0, 201.0), "passed", code);
    picture.path("M30 236 H198 L206 246 H22 Z", &edge);
    picture.text((114.0, 274.0), "your machine", ink.bold().middle());
    picture.text((114.0, 292.0), "the project as it is now", quiet.middle());

    let way = Line::new(theme.blue, 2.0);
    picture.arrow((222.0, 166.0), (322.0, 166.0), &way);
    picture.text((272.0, 154.0), "your files", ink.middle());
    picture.arrow((322.0, 206.0), (222.0, 206.0), &way);
    picture.text((272.0, 226.0), "output, ports,", ink.middle());
    picture.text((272.0, 243.0), "edits", ink.middle());
}

fn house(picture: &mut Picture) {
    let theme = picture.theme;
    let (ink, quiet) = (Font::new(13.0, theme.ink), Font::new(12.0, theme.quiet));
    let wall = Line::new(theme.edge, 2.0);
    picture.path("M320 114 L515 26 L710 114 M340 105 V376 H690 V105", &wall);
    picture.text((515.0, 76.0), "the host", ink.bold().middle());
    picture.text((515.0, 95.0), "any Linux you can reach with SSH", quiet.middle());

    let room = (102.0, 104.0);
    for (left, what, about, full) in
        [(352.0, "cargo test", "goes by itself", 0.35), (464.0, "a shell", "stays for days", 0.6)]
    {
        picture.block((left, 126.0), room, 6.0, theme.wash);
        picture.text((left + 51.0, 154.0), what, ink.bold().middle());
        picture.text((left + 51.0, 173.0), about, quiet.middle());
        picture.block((left + 12.0, 190.0), (78.0, 8.0), 4.0, theme.page);
        picture.block((left + 12.0, 190.0), (78.0 * full, 8.0), 4.0, theme.blue);
        picture.text((left + 51.0, 217.0), "its own disk", quiet.middle());
    }
    picture.frame((576.0, 126.0), room, 6.0, &Line::new(theme.edge, 1.5).dashed());
    picture.text((627.0, 174.0), "has left", ink.bold().middle());
    picture.text((627.0, 193.0), "nothing remains", quiet.middle());

    picture.block((352.0, 240.0), (326.0, 30.0), 6.0, theme.still);
    picture.text((515.0, 259.5), "one base for all, which nobody can change", quiet.middle());

    picture.line(&[(341.0, 284.0), (689.0, 284.0)], &Line::new(theme.orange, 3.0));
    let own = "the host's own files, services and accounts";
    picture.text((515.0, 324.0), own, ink.bold().middle());
    picture.text((515.0, 343.0), "out of reach for every guest", quiet.middle());
}

fn world(picture: &mut Picture) {
    let theme = picture.theme;
    let (ink, quiet) = (Font::new(13.0, theme.ink), Font::new(12.0, theme.quiet));
    let blue = Line::new(theme.blue, 1.5);
    picture.arrow((700.0, 150.0), (766.0, 150.0), &Line::new(theme.blue, 2.0));
    picture.path(
        "M828 150 A26 26 0 1 1 776 150 A26 26 0 1 1 828 150 M776 150 H828 \
         M802 124 C786 138 786 162 802 176 C818 162 818 138 802 124",
        &blue,
    );
    picture.text((802.0, 198.0), "the internet", ink.middle());

    let edge = Line::new(theme.edge, 1.5);
    picture.line(&[(700.0, 268.0), (744.0, 268.0)], &Line::new(theme.orange, 2.0));
    picture.line(&[(750.0, 252.0), (750.0, 284.0)], &Line::new(theme.orange, 3.0));
    picture.line(&[(802.0, 258.0), (802.0, 270.0)], &edge);
    picture.line(&[(782.0, 280.0), (782.0, 270.0), (822.0, 270.0), (822.0, 280.0)], &edge);
    for at in [(794.0, 244.0), (774.0, 280.0), (814.0, 280.0)] {
        picture.frame(at, (16.0, 14.0), 3.0, &edge);
    }
    picture.text((802.0, 316.0), "everything nearby", ink.middle());
    picture.text((802.0, 334.0), "home, other machines", quiet.middle());
}
