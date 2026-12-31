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

    Component { id: textComponent; Text { font.family: testTheme.fontVolume; font.weight: Font.Normal; font.pixelSize: 44; font.features: testTheme.tabularDigits } }
    Component { id: iconComponent; LucideIcon { } }

    function init() {
        settings.harnessOverride = "";
        settings.systemDark = true;
        settings.accents = {};
        settings.osdTheme = "";
        settings.requestBlur = true;
    }

    function test_resolution_data() {
        return [
            { tag: "system, dark desktop", mode: "system", systemDark: true, theme: "dark", flyout: dark },
            { tag: "system, light desktop", mode: "system", systemDark: false, theme: "light", flyout: light },
            { tag: "light", mode: "light", systemDark: true, theme: "light", flyout: light },
            { tag: "dark", mode: "dark", systemDark: false, theme: "dark", flyout: dark },
            { tag: "glass", mode: "glass", systemDark: false, theme: "glass", flyout: glass },
            { tag: "frosted", mode: "frosted", systemDark: false, theme: "frosted", flyout: frosted },
            { tag: "unknown", mode: "copper", systemDark: false, theme: "dark", flyout: dark },
            { tag: "empty", mode: "", systemDark: false, theme: "dark", flyout: dark }
        ];
    }
    function test_resolution(data) {
        settings.mode = data.mode;
        settings.systemDark = data.systemDark;
        compare(settings.resolvedTheme, data.theme);
        compare(settings.flyoutPalette.surfaceTop, data.flyout.surfaceTop);
        compare(settings.flyoutPalette.surfaceEnd, data.flyout.surfaceEnd);
        compare(settings.flyoutPalette.secondary, data.flyout.secondary);
    }

    function test_harness_override_wins() {
        settings.mode = "light";
        settings.harnessOverride = "glass";
        compare(settings.resolvedTheme, "glass");
        settings.harnessOverride = "";
        compare(settings.resolvedTheme, "light");
    }

    // The OSD follows the flyout unless it has a theme of its own.
    function test_osd_theme() {
        settings.mode = "system";
        settings.systemDark = false;
        compare(settings.resolvedOsdTheme, "light");
        compare(settings.osdPalette, settings.flyoutPalette);
        settings.mode = "frosted";
        compare(settings.osdPalette, settings.flyoutPalette);

        settings.accents = { glass: "#123456", frosted: "#654321" };
        for (const theme of ["light", "dark", "glass", "frosted"]) {
            settings.osdTheme = theme;
            compare(settings.resolvedOsdTheme, theme);
            compare(settings.resolvedTheme, "frosted");
            compare(settings.osdPalette.surfaceTop, ({ light: light, dark: dark, glass: glass, frosted: frosted })[theme].surfaceTop);
        }
        settings.osdTheme = "glass";
        compare(String(settings.osdPalette.sliderFill), "#123456");
        compare(String(settings.flyoutPalette.sliderFill), "#654321");
        // The flyout's theme no longer matters to it.
        settings.mode = "light";
        compare(settings.resolvedOsdTheme, "glass");
        // A capture pins both.
        settings.harnessOverride = "dark";
        compare(settings.resolvedOsdTheme, "dark");
    }

    // Only the see-through themes, and none with requestBlur=false.
    function test_flyout_blur() {
        for (const [theme, blur] of [["glass", true], ["dark", false], ["frosted", true], ["light", false], ["system", false]]) {
            settings.mode = theme;
            compare(settings.flyoutBlur, blur, theme);
            settings.requestBlur = false;
            compare(settings.flyoutBlur, false, theme);
            settings.requestBlur = true;
        }
        // The flyout's own theme counts, not the OSD's.
        settings.osdTheme = "glass";
        compare(settings.flyoutBlur, false);
    }

    // The tokens that show the accent in each theme; all others stay.
    function test_custom_accent_data() {
        const champagne = ["sliderFill", "muteOn", "settingsAccent", "stepperValue"];
        return [
            { tag: "light", own: "#688aa8", tokens: ["sliderFill", "sliderThumb"] },
            { tag: "dark", own: "#f1cd9e", tokens: champagne },
            { tag: "glass", own: "#f1cd9e", tokens: champagne },
            { tag: "frosted", own: "#f1cd9e", tokens: champagne }
        ];
    }
    function test_custom_accent(data) {
        settings.mode = data.tag;
        const all = ["ink", "secondary", "starting", "sliderFill", "sliderThumb", "sliderTrack", "muteOn",
            "switchOn", "tabUnderline", "settingsAccent", "stepperValue"];
        const normal = {};
        for (const token of all) normal[token] = String(settings.flyoutPalette[token]);
        for (const token of data.tokens) compare(normal[token], data.own, token);

        settings.accents = { [data.tag]: "#123456" };
        for (const token of all)
            compare(String(settings.flyoutPalette[token]), data.tokens.includes(token) ? "#123456" : normal[token], token);

        // Another theme's accent changes nothing here.
        settings.accents = { [data.tag === "dark" ? "light" : "dark"]: "#123456" };
        for (const token of all) compare(String(settings.flyoutPalette[token]), normal[token], token);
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
                "minus", "minus-bold", "play", "plus", "plus-bold", "power", "power-bold", "settings", "volume", "volume-1", "volume-2", "volume-x", "volume-x-osd"].map(n => ({ tag: n }));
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
