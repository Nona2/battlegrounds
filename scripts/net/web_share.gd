class_name WebShare
## Real web page boxes for the copy & paste codes, laid over the menu in the browser build.
##
## Inside itch.io's page the game runs in a frame from another site, and browsers block that frame
## from the clipboard API that Godot's own copy uses. A real page text box and button don't need
## that permission: the Copy button copies with the browser's own copy command (from the click
## itself), and the paste box takes Ctrl+V / right-click Paste like any web page.
## Each box sits exactly over a Godot control that keeps the layout (see place()).
## Does nothing outside the web build.

const OUT := "db-out"  # Your code (read-only text box).
const COPY := "db-copy"  # Copy button.
const IN := "db-in"  # Paste box.

const _INSTALL_JS := """
(function () {
	if (window.dbShare) return;
	var css = document.createElement('style');
	css.textContent =
		'.db-box{position:fixed;box-sizing:border-box;z-index:10;display:none;margin:0;' +
		'font:12px/1.3 Consolas,monospace;color:#e8f4ff;background:#212430;' +
		'border:2px solid rgba(89,217,255,.35);border-radius:6px;padding:5px 10px;outline:none}' +
		'.db-box:focus{border:3px solid #59d9ff}' +
		'textarea.db-box{resize:none;word-break:break-all;overflow:hidden}' +
		'button.db-box{font:bold 17px sans-serif;background:#333645;color:#fff;cursor:pointer;padding:0}' +
		'button.db-box:hover{background:#454d66;border-color:#59d9ff}' +
		'button.db-box:disabled{background:#292b36;color:#777;border-color:rgba(89,217,255,.12);cursor:default}' +
		'input.db-box::placeholder{color:#7d8799}';
	document.head.appendChild(css);
	var S = window.dbShare = {submit: false, boxes: {}};
	function make(tag, id) {
		var e = document.createElement(tag);
		e.id = id;
		e.className = 'db-box';
		// Keep typing in the boxes away from the game's own keyboard handling.
		['keydown', 'keyup', 'keypress'].forEach(function (t) {
			e.addEventListener(t, function (ev) { ev.stopPropagation(); });
		});
		document.body.appendChild(e);
		S.boxes[id] = {el: e, rect: null};
		return e;
	}
	var out = make('textarea', 'db-out');
	out.readOnly = true;
	out.spellcheck = false;
	out.placeholder = 'Your code appears here.';
	out.addEventListener('focus', function () { out.select(); });
	var copy = make('button', 'db-copy');
	copy.textContent = 'Copy';
	copy.disabled = true;
	copy.addEventListener('click', function () {
		out.focus();
		out.setSelectionRange(0, out.value.length);
		var ok = false;
		try { ok = document.execCommand('copy'); } catch (e) {}
		if (ok) { copy.textContent = 'Copied!'; return; }
		copy.textContent = 'Ctrl+C';  // The code is selected; copy it by hand.
		if (navigator.clipboard) {
			navigator.clipboard.writeText(out.value).then(function () { copy.textContent = 'Copied!'; }, function () {});
		}
	});
	var inp = make('input', 'db-in');
	inp.placeholder = 'Paste the code you received (Ctrl+V)';
	inp.spellcheck = false;
	inp.autocomplete = 'off';
	inp.addEventListener('keydown', function (ev) {
		if (ev.key === 'Enter') { S.submit = true; ev.preventDefault(); }
	});
	// x, y, w, h are in the game window's pixels; the canvas may be scaled on the page.
	S.layout = function (id) {
		var b = S.boxes[id], c = document.getElementById('canvas') || document.querySelector('canvas');
		if (!b.rect || !c) { b.el.style.display = 'none'; return; }
		var r = c.getBoundingClientRect(), s = r.width / (c.width || r.width);
		b.el.style.left = (r.left + b.rect[0] * s) + 'px';
		b.el.style.top = (r.top + b.rect[1] * s) + 'px';
		b.el.style.width = (b.rect[2] * s) + 'px';
		b.el.style.height = (b.rect[3] * s) + 'px';
		// Text and padding follow the game's scale, so the boxes look the same at any size.
		var px = Math.min(b.rect[3] * s, 80);
		b.el.style.fontSize = Math.max(7, px * ({'db-out': 0.17, 'db-copy': 0.28, 'db-in': 0.34}[id])) + 'px';
		b.el.style.padding = (id === 'db-copy' ? 0 : Math.max(2, px * 0.08)) + 'px ' + Math.max(3, px * 0.2) + 'px';
		b.el.style.display = 'block';
	};
	S.place = function (id, x, y, w, h) { S.boxes[id].rect = [x, y, w, h]; S.layout(id); };
	S.hide = function (id) { S.boxes[id].rect = null; S.layout(id); };
	window.addEventListener('resize', function () { for (var id in S.boxes) S.layout(id); });
})();
"""

static var _installed := false
static var _placed := {}  # id -> last Rect2 sent, so unchanged boxes aren't re-sent every frame.


static func available() -> bool:
	return OS.has_feature("web")


static func _js(code: String) -> Variant:
	if not available():
		return null
	if not _installed:
		JavaScriptBridge.eval(_INSTALL_JS, true)
		_installed = true
	return JavaScriptBridge.eval(code, true)


## Shows box `id` over `control` (or hides it if the control isn't visible).
static func place(id: String, control: Control) -> void:
	if not available():
		return
	if not control.is_visible_in_tree():
		hide(id)
		return
	var xf := control.get_viewport().get_final_transform() * control.get_global_transform_with_canvas()
	var rect := Rect2(xf.origin, control.size * xf.get_scale())
	var last = _placed.get(id)
	if last is Rect2 and last == rect:
		return
	_placed[id] = rect
	_js("dbShare.place('%s', %f, %f, %f, %f)" % [id, rect.position.x, rect.position.y, rect.size.x, rect.size.y])


static func hide(id: String) -> void:
	if not available() or (_placed.has(id) and not _placed[id] is Rect2):
		return
	_placed[id] = null
	_js("dbShare.hide('%s')" % id)


static func hide_all() -> void:
	for id in [OUT, COPY, IN]:
		hide(id)


## Puts your code in the read-only box and enables Copy (empty text disables it).
static func set_code(text: String) -> void:
	_js("dbShare.boxes['%s'].el.value = %s; var b = dbShare.boxes['%s'].el; b.disabled = %s; b.textContent = 'Copy';"
		% [OUT, JSON.stringify(text), COPY, "true" if text.is_empty() else "false"])


## What's in the paste box.
static func pasted() -> String:
	var v = _js("dbShare.boxes['%s'].el.value" % IN)
	return str(v) if v != null else ""


static func clear_pasted() -> void:
	_js("dbShare.boxes['%s'].el.value = ''" % IN)


## True once after Enter was pressed in the paste box.
static func take_submit() -> bool:
	# Passed back as text: a plain JavaScript true/false doesn't come through eval() reliably.
	var v = _js("(function () { var s = dbShare.submit; dbShare.submit = false; return s ? 'yes' : 'no'; })()")
	return str(v) == "yes"
