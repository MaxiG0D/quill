/// Wraps a message's HTML in a page that fits the reading column.
enum HTMLDocument {
    /// Mail is designed for a white page, so the page stays light in Dark Mode, as it does in Gmail,
    /// unless `darkAdapted` asks for a dark one.
    ///
    /// A dark page uses the sender's own dark styles when the message has them. Otherwise
    /// `adaptScript` recolors it element by element, leaving pictures as they are.
    ///
    /// A viewport the sender set is dropped: one built for a desktop width would have the
    /// whole page drawn small, out of reach of the fitting below.
    static func page(for html: String, darkAdapted: Bool = false) -> String {
        var html = html.replacingOccurrences(
            of: #"<meta\b[^>]*\bname\s*=\s*["']?viewport\b[^>]*>"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        // Drop meta refreshes so a sender cannot redirect the message view to another page.
        html = html.replacingOccurrences(
            of: #"<meta\b[^>]*\bhttp-equiv\s*=\s*["']?refresh\b[^>]*>"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        // The page states its own color scheme below; one nested in the message would contradict it.
        html = html.replacingOccurrences(
            of: #"<meta\b[^>]*\bname\s*=\s*["']?(?:supported-)?color-schemes?\b[^>]*>"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        html = securePictures(in: html)
        let usesOwnDarkStyles = darkAdapted && hasOwnDarkStyles(html)
        let colorScheme = usesOwnDarkStyles ? "light dark" : "light only"
        // Marks a page for `adaptScript`, and keeps its message unseen until that has run.
        let adapts = darkAdapted && !usesOwnDarkStyles ? " data-quill-adapt" : ""
        let paper = darkAdapted
            ? "html { background: #141a19; color: #e6e8e6; }"
            : "html { background: #fff; color: #1f1f1f; }"
        return """
        <!doctype html>
        <html\(adapts)>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, shrink-to-fit=no">
        <meta name="color-scheme" content="\(colorScheme)">
        <meta name="referrer" content="no-referrer">
        <style>
        \(paper)
        html { -webkit-text-size-adjust: 100%; }
        html[data-quill-adapt]:not([data-quill-dark]) #quill-message { visibility: hidden; }
        body { margin: 0; padding: 0; font: -apple-system-body; overflow-wrap: break-word; }
        img { max-width: 100%; height: auto; }
        [data-quill-wide] { min-width: 0 !important; max-width: 100% !important; box-sizing: border-box !important; }
        table[data-quill-wide] { width: 100% !important; }
        [data-quill-wide]:not(table) { width: auto !important; }
        img[data-quill-wide] { height: auto !important; }
        [data-quill-narrow-left] { padding-left: 24px !important; }
        [data-quill-narrow-right] { padding-right: 24px !important; }
        </style>
        </head>
        <body><div id="quill-message">\(html)</div></body>
        </html>
        """
    }

    /// Whether the sender wrote styles for Dark Mode, which are then used as they are.
    static func hasOwnDarkStyles(_ html: String) -> Bool {
        html.range(of: #"prefers-color-scheme\s*:\s*dark"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Recolors a light message for a dark page, once: light backgrounds and borders turn dark
    /// and dark text turns light, each keeping its hue. Pictures are left alone, and so is
    /// anything drawn over a background picture, whose text was chosen to read on it.
    ///
    /// Every color is read before any is written, so no change is read back as the original.
    /// It runs as soon as the page is parsed, so its light original is never drawn.
    static let adaptScript = """
    (function () {
        var root = document.documentElement;
        // Half a page would leave the rest light, so it waits for all of it.
        if (!root.hasAttribute("data-quill-adapt") || root.hasAttribute("data-quill-dark") || document.readyState === "loading") { return; }
        root.setAttribute("data-quill-dark", "");
        function parse(value) {
            var match = /rgba?\\(([^)]+)\\)/.exec(value);
            if (!match) { return null; }
            var parts = match[1].split(/[ ,\\/]+/).filter(Boolean).map(parseFloat);
            var alpha = parts.length > 3 ? parts[3] : 1;
            return alpha === 0 ? null : { r: parts[0] / 255, g: parts[1] / 255, b: parts[2] / 255, a: alpha };
        }
        function hsl(c) {
            var max = Math.max(c.r, c.g, c.b), min = Math.min(c.r, c.g, c.b), l = (max + min) / 2, h = 0, s = 0;
            if (max !== min) {
                var d = max - min;
                s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
                h = max === c.r ? (c.g - c.b) / d + (c.g < c.b ? 6 : 0) : max === c.g ? (c.b - c.r) / d + 2 : (c.r - c.g) / d + 4;
                h *= 60;
            }
            return { h: h, s: s * 100, l: l };
        }
        function css(c, l) {
            return "hsla(" + c.h.toFixed(1) + "," + c.s.toFixed(1) + "%," + (l * 100).toFixed(1) + "%," + c.a + ")";
        }
        // Light grounds turn dark: white becomes the page's own dark, mid tones stay where they are.
        function ground(value) {
            var c = parse(value);
            if (!c) { return null; }
            var h = hsl(c); h.a = c.a;
            return h.l > 0.5 ? css(h, 0.09 + (1 - h.l) * 0.82) : null;
        }
        // Dark ink turns light: black becomes near white, colored ink keeps enough light to read.
        function ink(value) {
            var c = parse(value);
            if (!c) { return null; }
            var h = hsl(c); h.a = c.a;
            return h.l < 0.6 ? css(h, 0.9 - h.l * 0.5) : null;
        }
        var skipped = [];
        var changes = [];
        var elements = [document.body].concat(Array.prototype.slice.call(document.getElementById("quill-message").querySelectorAll("*")));
        elements.forEach(function (element) {
            if (skipped.some(function (ancestor) { return ancestor.contains(element); })) { return; }
            var tag = element.tagName;
            if (tag === "IMG" || tag === "PICTURE" || tag === "VIDEO" || tag === "svg" || tag === "CANVAS") { return; }
            var style = getComputedStyle(element);
            if (style.backgroundImage && style.backgroundImage !== "none") { skipped.push(element); return; }
            var change = { element: element, color: ink(style.color), background: ground(style.backgroundColor) };
            ["Top", "Right", "Bottom", "Left"].forEach(function (side) {
                if (parseFloat(style["border" + side + "Width"]) > 0) { change["border" + side] = ground(style["border" + side + "Color"]); }
            });
            changes.push(change);
        });
        changes.forEach(function (change) {
            var s = change.element.style;
            if (change.color) { s.setProperty("color", change.color, "important"); }
            if (change.background) { s.setProperty("background-color", change.background, "important"); }
            ["Top", "Right", "Bottom", "Left"].forEach(function (side) {
                if (change["border" + side]) { s.setProperty("border-" + side.toLowerCase() + "-color", change["border" + side], "important"); }
            });
        });
    })();
    """

    /// Pictures a page cannot fetch as written: plain `http` ones, which the system refuses, and
    /// ones given without a scheme, which have nothing to be relative to inside a message.
    static func securePictures(in html: String) -> String {
        var html = html
        for (pattern, template) in [
            (#"(<img\b[^>]*?\bsrc\s*=\s*["'])http://"#, "$1https://"),
            (#"(<img\b[^>]*?\bsrc\s*=\s*["'])//"#, "$1https://"),
            (#"(<(?:td|table|div|body|v:fill|v:background)\b[^>]*?\b(?:background|src)\s*=\s*["'])http://"#, "$1https://"),
            (#"(url\(\s*["']?)http://"#, "$1https://"),
            (#"(url\(\s*["']?)//"#, "$1https://"),
        ] {
            html = html.replacingOccurrences(of: pattern, with: template, options: [.regularExpression, .caseInsensitive])
        }
        return html
    }

    /// Fits a page to its view, then reports `[height, isSettled]`: its height in points, and
    /// 1 when no picture still to arrive can change that height, because each one has loaded
    /// or states its size.
    ///
    /// A page laid out wider than its view is first let to flow at that width, as Gmail does,
    /// so a fixed-width design wraps at a readable size. Only what still overflows is shrunk.
    static func fitScript(width: Double) -> String {
        """
        (function () {
            var message = document.getElementById("quill-message");
            message.style.zoom = 1;
            var marks = ["data-quill-wide", "data-quill-narrow-left", "data-quill-narrow-right"];
            Array.prototype.forEach.call(message.querySelectorAll("[" + marks.join("],[") + "]"), function (element) {
                marks.forEach(function (mark) { element.removeAttribute(mark); });
            });
            var available = \(width) || document.documentElement.clientWidth;
            // Held to the view's width even if the engine lays the page out wider.
            message.style.maxWidth = available + "px";
            if (message.scrollWidth > available + 1) {
                var elements = Array.prototype.slice.call(message.querySelectorAll("*"));
                elements.forEach(function (element) {
                    if (element.getBoundingClientRect().width > available + 1) {
                        element.setAttribute("data-quill-wide", "");
                    }
                });
                // Margins drawn for a wide screen would leave a narrow column of text on a small one.
                elements.forEach(function (element) {
                    var style = getComputedStyle(element);
                    if (parseFloat(style.paddingLeft) > 24) { element.setAttribute("data-quill-narrow-left", ""); }
                    if (parseFloat(style.paddingRight) > 24) { element.setAttribute("data-quill-narrow-right", ""); }
                });
            }
            var needed = message.scrollWidth;
            if (needed > available + 1) { message.style.zoom = available / needed; }
            // A picture that failed would show the engine's broken-image box; show nothing instead.
            Array.prototype.forEach.call(document.images, function (image) {
                if (image.complete && image.naturalWidth === 0 && image.getAttribute("src")) {
                    image.style.visibility = "hidden";
                }
            });
            var settled = Array.prototype.every.call(document.images, function (image) {
                return image.complete || (image.getAttribute("width") && image.getAttribute("height"));
            });
            var height = Math.max(message.getBoundingClientRect().height, document.body.scrollHeight);
            return [Math.ceil(height), settled ? 1 : 0];
        })()
        """
    }
}
