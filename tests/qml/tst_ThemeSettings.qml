// QtTest for the theme setting's resolution to palettes, and for the fonts
// and icons the flyout bundles, run by scripts/test-qml.sh.

pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../../plasmoid/contents/ui"

TestCase {
    id: tc
    name: "ThemeSettings"
    when: windowShown
    width: 200
    height: 200

    ThemeSettings { id: settings; mode: "system" }
    Theme { id: testTheme }

    FlyoutPaletteLight { id: light }
    FlyoutPaletteDark { id: dark }
    FlyoutPaletteGlass { id: glass }
    FlyoutPaletteFrosted { id: frosted }
    LightPalette { id: osdLight }
    DarkPalette { id: osdDark }

    Component { id: textComponent; Text { font.family: testTheme.fontVolume; font.weight: Font.Normal; font.pixelSize: 44; font.features: testTheme.tabularDigits } }
    Component { id: iconComponent; LucideIcon { } }

    function init() {
        settings.harnessOverride = "";
        settings.systemDark = true;
    }

    function test_resolution_data() {
        return [
            { tag: "system, dark desktop", mode: "system", systemDark: true, theme: "dark", flyout: dark, osd: osdDark },
            { tag: "system, light desktop", mode: "system", systemDark: false, theme: "light", flyout: light, osd: osdLight },
            { tag: "light", mode: "light", systemDark: true, theme: "light", flyout: light, osd: osdLight },
            { tag: "dark", mode: "dark", systemDark: false, theme: "dark", flyout: dark, osd: osdDark },
            { tag: "glass", mode: "glass", systemDark: false, theme: "glass", flyout: glass, osd: osdDark },
            { tag: "frosted", mode: "frosted", systemDark: false, theme: "frosted", flyout: frosted, osd: osdDark },
            { tag: "unknown", mode: "copper", systemDark: false, theme: "dark", flyout: dark, osd: osdDark },
            { tag: "empty", mode: "", systemDark: false, theme: "dark", flyout: dark, osd: osdDark }
        ];
    }
    function test_resolution(data) {
        settings.mode = data.mode;
        settings.systemDark = data.systemDark;
        compare(settings.resolvedTheme, data.theme);
        compare(settings.flyoutPalette.surfaceTop, data.flyout.surfaceTop);
        compare(settings.flyoutPalette.surfaceEnd, data.flyout.surfaceEnd);
        compare(settings.flyoutPalette.secondary, data.flyout.secondary);
        compare(settings.osdPalette.osdGradientTop, data.osd.osdGradientTop);
        compare(settings.osdPalette.isLight, data.osd.isLight);
    }

    function test_harness_override_wins() {
        settings.mode = "light";
        settings.harnessOverride = "glass";
        compare(settings.resolvedTheme, "glass");
        settings.harnessOverride = "";
        compare(settings.resolvedTheme, "light");
    }

    function test_opacity_is_fixed_per_theme() {
        fuzzyCompare(light.surfaceTop.a, 1, 0.001);
        fuzzyCompare(dark.surfaceTop.a, 1, 0.001);
        fuzzyCompare(glass.surfaceTop.a, 0.3, 0.003);
        fuzzyCompare(frosted.surfaceTop.a, 0.6, 0.003);
        for (const p of [light, dark, glass, frosted])
            fuzzyCompare(p.menu.a, 1, 0.001);
    }

    function test_bundled_fonts_load() {
        compare(testTheme.fontUi, "Figtree");
        compare(testTheme.fontVolume, "Manrope");
        compare(testTheme.fontDisplay, "Space Grotesk");
        compare(testTheme.fontMono, "JetBrains Mono");
    }

    // Each weight is its own file. With a variable font file every weight
    // came out at the thinnest one, and so equally wide.
    function test_figtree_weights_differ() {
        const label = createTemporaryObject(textComponent, tc, { text: "Devialet Expert 140 Pro" });
        label.font.family = testTheme.fontUi;
        const widths = [Font.Normal, Font.Medium, Font.DemiBold].map(weight => {
            label.font.weight = weight;
            return label.implicitWidth;
        });
        verify(widths[0] < widths[1] && widths[1] < widths[2], "widths " + widths);
    }

    // The readout must not change width with the value.
    function test_volume_digits_are_tabular() {
        const label = createTemporaryObject(textComponent, tc, { text: "0000" });
        const width = label.implicitWidth;
        for (let d = 1; d < 10; ++d) {
            label.text = String(d).repeat(4);
            fuzzyCompare(label.implicitWidth, width, 0.01, "digit " + d);
        }
    }

    function test_every_icon_loads_data() {
        return ["arrow-left", "arrow-up-right", "cable", "check", "check-light", "chevron-down", "circle-alert",
                "minus", "minus-bold", "play", "plus", "plus-bold", "power", "power-bold", "settings", "volume-x"].map(n => ({ tag: n }));
    }
    function test_every_icon_loads(data) {
        const icon = createTemporaryObject(iconComponent, tc, { glyph: data.tag });
        const image = findChild(icon, "lucideImage");
        tryCompare(image, "status", Image.Ready);
        verify(String(image.source).endsWith("/icons/lucide/" + data.tag + ".svg"));
        // A name would be looked up in the user's icon theme.
        compare(image.name, "");
        compare(icon.implicitWidth, 17);
    }
}
