.pragma library
// Tiny Markdown <-> HTML converter for desktop notes stored in Trilium.
// toHtml() emits only a small, fixed subset of the HTML Trilium's editor uses
// (paragraphs, h2-h4, lists, to-do lists, quotes, code blocks, bold/italic/code/links),
// and fromHtml() is its exact inverse for that subset. A note is only editable on the
// desktop when toHtml(fromHtml(html)) reproduces the stored HTML, so notes that were
// edited in Trilium's rich editor are never silently flattened.

function esc(s) {
    return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

function unesc(s) {
    return s.replace(/&nbsp;/g, " ").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"")
        .replace(/&#39;/g, "'").replace(/&#x27;/g, "'").replace(/&amp;/g, "&");
}

function inline(text) {
    // escape first, then apply inline markup on the escaped text
    let s = esc(text);
    const codes = [];
    s = s.replace(/`([^`\n]+)`/g, function (m, c) { codes.push(c); return "\u0000" + (codes.length - 1) + "\u0000"; });
    s = s.replace(/\[([^\]\n]+)\]\(((?:https?|mailto|file):[^\s)]+)\)/g, function (m, t, u) { return "<a href=\"" + u + "\">" + t + "</a>"; });
    s = s.replace(/\*\*([^*\n]+)\*\*/g, "<strong>$1</strong>");
    s = s.replace(/(^|[^*\w])\*([^*\n]+)\*(?=[^*\w]|$)/g, "$1<em>$2</em>");
    s = s.replace(/\u0000(\d+)\u0000/g, function (m, i) { return "<code>" + codes[+i] + "</code>"; });
    return s;
}

function toHtml(md) {
    const lines = (md || "").replace(/\r\n?/g, "\n").split("\n");
    const out = [];
    let para = [];
    let list = null;    // {tag: "ul"|"ol"|"todo", items: []}
    let quote = [];
    let i = 0;

    function flushPara() {
        if (para.length) out.push("<p>" + para.map(inline).join("<br>") + "</p>");
        para = [];
    }
    function flushList() {
        if (!list) return;
        if (list.tag === "todo") {
            out.push("<ul class=\"todo-list\">" + list.items.map(function (it) {
                return "<li><label class=\"todo-list__label\"><input type=\"checkbox\"" + (it.done ? " checked=\"checked\"" : "")
                    + " disabled=\"disabled\"><span class=\"todo-list__label__description\">" + inline(it.text)
                    + "</span></label></li>";
            }).join("") + "</ul>");
        } else {
            out.push("<" + list.tag + ">" + list.items.map(function (it) { return "<li>" + inline(it.text) + "</li>"; }).join("") + "</" + list.tag + ">");
        }
        list = null;
    }
    function flushQuote() {
        if (quote.length) out.push("<blockquote><p>" + quote.map(inline).join("<br>") + "</p></blockquote>");
        quote = [];
    }
    function flushAll() { flushPara(); flushList(); flushQuote(); }

    while (i < lines.length) {
        const line = lines[i];
        let m;
        if (/^```/.test(line)) {
            flushAll();
            const code = [];
            i++;
            while (i < lines.length && !/^```\s*$/.test(lines[i])) { code.push(lines[i]); i++; }
            out.push("<pre><code class=\"language-text-plain\">" + esc(code.join("\n")) + "</code></pre>");
            i++;
            continue;
        }
        if (/^\s*$/.test(line)) { flushAll(); i++; continue; }
        if ((m = /^(#{1,3}) +(.*\S)\s*$/.exec(line))) {
            flushAll();
            const lvl = m[1].length + 1;
            out.push("<h" + lvl + ">" + inline(m[2]) + "</h" + lvl + ">");
            i++; continue;
        }
        if ((m = /^[-*] \[( |x|X)\] (.*)$/.exec(line))) {
            flushPara(); flushQuote();
            if (!list || list.tag !== "todo") { flushList(); list = { tag: "todo", items: [] }; }
            list.items.push({ done: m[1] !== " ", text: m[2] });
            i++; continue;
        }
        if ((m = /^[-*] (.*)$/.exec(line))) {
            flushPara(); flushQuote();
            if (!list || list.tag !== "ul") { flushList(); list = { tag: "ul", items: [] }; }
            list.items.push({ text: m[1] });
            i++; continue;
        }
        if ((m = /^\d+[.)] (.*)$/.exec(line))) {
            flushPara(); flushQuote();
            if (!list || list.tag !== "ol") { flushList(); list = { tag: "ol", items: [] }; }
            list.items.push({ text: m[1] });
            i++; continue;
        }
        if ((m = /^> ?(.*)$/.exec(line))) {
            flushPara(); flushList();
            quote.push(m[1]);
            i++; continue;
        }
        flushList(); flushQuote();
        para.push(line);
        i++;
    }
    flushAll();
    return out.join("");
}

function inlineBack(h) {
    let s = h;
    s = s.replace(/<code>([\s\S]*?)<\/code>/g, function (m, c) { return "`" + c + "`"; });
    s = s.replace(/<strong>([\s\S]*?)<\/strong>/g, "**$1**");
    s = s.replace(/<em>([\s\S]*?)<\/em>/g, "*$1*");
    s = s.replace(/<a href="([^"]*)">([\s\S]*?)<\/a>/g, function (m, u, t) { return "[" + t + "](" + unesc(u) + ")"; });
    s = s.replace(/<br\s*\/?>/g, "\n");
    s = s.replace(/<[^>]+>/g, "");
    return unesc(s);
}

function fromHtml(html) {
    const src = (html || "").trim();
    const blocks = [];
    const re = /<(p|h2|h3|h4|ul|ol|blockquote|pre)(\s[^>]*)?>([\s\S]*?)<\/\1>/g;
    let m;
    let last = 0;
    let leftover = false;
    while ((m = re.exec(src))) {
        if (src.slice(last, m.index).trim()) leftover = true;
        last = re.lastIndex;
        const tag = m[1], attrs = m[2] || "", body = m[3];
        if (tag === "p") blocks.push(inlineBack(body));
        else if (tag === "h2" || tag === "h3" || tag === "h4") blocks.push("#".repeat(+tag[1] - 1) + " " + inlineBack(body).replace(/\n/g, " "));
        else if (tag === "blockquote") {
            const inner = body.replace(/^<p>/, "").replace(/<\/p>$/, "");
            blocks.push(inlineBack(inner).split("\n").map(function (l) { return "> " + l; }).join("\n"));
        } else if (tag === "pre") {
            const code = body.replace(/^<code[^>]*>/, "").replace(/<\/code>$/, "");
            blocks.push("```\n" + unesc(code) + "\n```");
        } else {
            const items = [];
            const li = /<li>([\s\S]*?)<\/li>/g;
            let x, n = 1;
            const todo = /todo-list/.test(attrs);
            while ((x = li.exec(body))) {
                if (todo) {
                    const done = /checked/.test(x[1].split("<span")[0]);
                    const t = x[1].replace(/^[\s\S]*?<span[^>]*>/, "").replace(/<\/span><\/label>$/, "");
                    items.push("- [" + (done ? "x" : " ") + "] " + inlineBack(t));
                } else if (tag === "ol") {
                    items.push((n++) + ". " + inlineBack(x[1]));
                } else {
                    items.push("- " + inlineBack(x[1]));
                }
            }
            blocks.push(items.join("\n"));
        }
    }
    if (src.slice(last).trim()) leftover = true;
    if (!blocks.length && src) return { text: inlineBack(src), leftover: true };
    return { text: blocks.join("\n\n"), leftover: leftover };
}

function normalize(html) {
    return (html || "").replace(/>\s+</g, "><").replace(/<br\s*\/>/g, "<br>").replace(/&nbsp;/g, " ").trim();
}

// Returns the Markdown source if `html` is exactly what toHtml() would produce, else null.
function editableText(html) {
    const r = fromHtml(html);
    if (r.leftover) return null;
    return normalize(toHtml(r.text)) === normalize(html) ? r.text : null;
}

// Plain-text preview for lists
function preview(html, max) {
    const t = unesc((html || "").replace(/<\/(p|h\d|li|blockquote|pre)>/g, " ").replace(/<[^>]+>/g, "")).replace(/\s+/g, " ").trim();
    return t.length > (max || 120) ? t.slice(0, (max || 120) - 1) + "…" : t;
}

// HTML that Qt's rich text engine can show safely (no remote images, no scripts)
function viewerHtml(html) {
    return (html || "")
        .replace(/<script[\s\S]*?<\/script>/gi, "")
        .replace(/<style[\s\S]*?<\/style>/gi, "")
        .replace(/<img[^>]*>/gi, "<i>[image]</i>")
        .replace(/<input[^>]*checked[^>]*>/gi, "☑ ")
        .replace(/<input[^>]*>/gi, "☐ ");
}

// First line of the text becomes the title when the title field is empty
function deriveTitle(text) {
    const first = (text || "").split("\n").map(function (l) { return l.replace(/^[#>\-*\d.\[\]xX )]+/, "").trim(); })
        .filter(function (l) { return l.length; })[0] || "";
    return first.length > 60 ? first.slice(0, 59) + "…" : first;
}
