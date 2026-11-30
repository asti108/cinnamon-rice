// node tests/test_md.js  — unit tests for quickshell/lib/md.js
const fs = require("fs");
const path = require("path");
const src = fs.readFileSync(path.join(__dirname, "../quickshell/lib/md.js"), "utf8").replace(/^\.pragma library\s*/, "");
const md = new Function(src + "; return {toHtml, fromHtml, editableText, preview, viewerHtml, deriveTitle, normalize};")();

let fails = 0, n = 0;
function eq(a, b, msg) {
    n++;
    if (a !== b) { fails++; console.log("FAIL:", msg, "\n  got:     ", JSON.stringify(a), "\n  expected:", JSON.stringify(b)); }
}

const samples = [
    "hello",
    "Buy milk\nand bread",
    "# Title\n\nSome **bold** and *italic* and `code` text.",
    "## Sub\n### Subsub",
    "- one\n- two\n- three",
    "1. first\n2. second",
    "- [ ] todo\n- [x] done item",
    "> quoted\n> more",
    "```\nconst a = 1 < 2 && 3 > 2;\n  indented\n```",
    "Link [Trilium](https://example.com/a?b=1&c=2) here",
    "Mix\n\n- a\n- b\n\n1. c\n\n- [ ] d\n\ntext after",
    "Special <chars> & \"quotes\" 'single'",
    "Polish: zażółć gęślą jaźń",
    "line with trailing spaces   \nnext",
];
for (const s of samples) {
    const html = md.toHtml(s);
    const back = md.fromHtml(html);
    eq(back.leftover, false, "no leftover for " + JSON.stringify(s));
    eq(md.toHtml(back.text), html, "html round trip for " + JSON.stringify(s));
    eq(md.editableText(html) !== null, true, "editable for " + JSON.stringify(s));
}

eq(md.toHtml("# Title"), "<h2>Title</h2>", "h1 -> h2");
eq(md.toHtml("a\nb"), "<p>a<br>b</p>", "soft break");
eq(md.toHtml("- [x] done"), "<ul class=\"todo-list\"><li><label class=\"todo-list__label\"><input type=\"checkbox\" checked=\"checked\" disabled=\"disabled\"><span class=\"todo-list__label__description\">done</span></label></li></ul>", "todo html");
eq(md.toHtml("x < y & z"), "<p>x &lt; y &amp; z</p>", "escaping");
eq(md.toHtml("2*3*4 not italic"), "<p>2*3*4 not italic</p>", "no italic inside words");
eq(md.toHtml("<script>alert(1)</script>"), "<p>&lt;script&gt;alert(1)&lt;/script&gt;</p>", "no html injection");

// Notes edited in Trilium's rich editor must not be editable on the desktop
eq(md.editableText("<p>Hello <span style=\"color:red\">red</span></p>"), null, "foreign span -> read only");
eq(md.editableText("<figure class=\"table\"><table><tr><td>1</td></tr></table></figure>"), null, "table -> read only");
eq(md.editableText("<p>ok</p><img src=\"api/images/x\">"), null, "image -> read only");
eq(md.editableText("<p><strong>a</strong></p>"), "**a**", "simple strong editable");
eq(md.editableText("<p>a</p>\n<p>b</p>"), "a\n\nb", "whitespace between blocks tolerated");

eq(md.preview("<h2>T</h2><p>Body &amp; more</p>", 50), "T Body & more", "preview");
eq(md.deriveTitle("\n\n# Shopping list\n- milk"), "Shopping list", "derive title");
eq(md.deriveTitle("- [ ] call mum"), "call mum", "derive title todo");
eq(md.viewerHtml("<p>a</p><img src=\"x\"><script>x</script>"), "<p>a</p><i>[image]</i>", "viewer sanitising");

console.log(`${n - fails}/${n} passed`);
process.exit(fails ? 1 : 0);
