.pragma library

var MAX_TEXT_LEN = 240;

// Neutralizes markup-shaped characters and control chars before passing
// untrusted/dynamic text into Omarchy components whose Text.textFormat cannot
// be overridden by a plugin (tooltips, Button labels, Dropdown options, etc.).
function sanitizePlain(raw, maxLen) {
  var limit = typeof maxLen === "number" && maxLen > 0 ? maxLen : MAX_TEXT_LEN;
  var s = raw === undefined || raw === null ? "" : String(raw);
  s = s.replace(/[\r\n\t]+/g, " ").replace(/[\u0000-\u001F\u007F-\u009F]/g, "");
  s = s.replace(/</g, "\u2039").replace(/>/g, "\u203A");
  s = s.trim();
  if (s.length > limit) {
    s = s.slice(0, Math.max(1, limit - 1)).trim() + "\u2026";
  }
  return s;
}

function parseJsonSafe(raw) {
  if (!raw || typeof raw !== "string") return null;
  var trimmed = raw.trim();
  if (!trimmed) return null;
  try {
    return JSON.parse(trimmed);
  } catch (e) {
    return null;
  }
}

function formatBadge(fmt) {
  var f = String(fmt || "auto").toLowerCase();
  if (f === "toml") return "TOML";
  if (f === "jsonc" || f === "json") return "JSON";
  if (f === "hyprconf") return "HYPR";
  if (f === "hyprlua") return "LUA";
  if (f === "tmux") return "TMUX";
  if (f === "space-kv") return "CONF";
  if (f === "ini") return "INI";
  if (f === "kv") return "KV";
  return "AUTO";
}

function filterConfigs(configs, query) {
  if (!Array.isArray(configs)) return [];
  var q = String(query || "").trim().toLowerCase();
  if (!q) return configs;
  var out = [];
  for (var i = 0; i < configs.length; i++) {
    var c = configs[i];
    if (!c) continue;
    var hay = (
      String(c.name || "") + " " +
      String(c.tagline || "") + " " +
      String(c.category || "") + " " +
      String(c.displayPath || c.path || "") + " " +
      String(c.detectedFormat || c.format || "")
    ).toLowerCase();
    if (hay.indexOf(q) !== -1) out.push(c);
  }
  return out;
}

// Flattens configs into category headers + config rows with flat selectable index
function flattenCategorizedConfigs(configs) {
  if (!Array.isArray(configs)) return [];
  var rows = [];
  var lastCat = "";
  for (var i = 0; i < configs.length; i++) {
    var c = configs[i];
    if (!c) continue;
    var cat = String(c.category || "Custom");
    if (cat !== lastCat) {
      rows.push({
        rowKind: "category",
        categoryName: cat
      });
      lastCat = cat;
    }
    rows.push({
      rowKind: "config",
      configIndex: i,
      config: c
    });
  }
  return rows;
}

function flattenFilteredRows(sections, query) {
  if (!Array.isArray(sections)) return [];
  var q = String(query || "").trim().toLowerCase();
  var rows = [];
  for (var s = 0; s < sections.length; s++) {
    var sec = sections[s];
    if (!sec || !Array.isArray(sec.items)) continue;
    var matched = [];
    for (var i = 0; i < sec.items.length; i++) {
      var it = sec.items[i];
      if (!it) continue;
      if (q) {
        var hay = (
          String(it.label || "") + " " +
          String(it.key || "") + " " +
          String(it.section || "") + " " +
          String(it.description || "") + " " +
          String(it.value === undefined || it.value === null ? "" : it.value)
        ).toLowerCase();
        if (hay.indexOf(q) === -1) continue;
      }
      matched.push(it);
    }
    if (matched.length > 0) {
      rows.push({
        rowKind: "section",
        sectionName: String(sec.name || "General")
      });
      for (var m = 0; m < matched.length; m++) {
        rows.push({
          rowKind: "item",
          item: matched[m]
        });
      }
    }
  }
  return rows;
}

function sanitizeDropdownOptions(options) {
  if (!Array.isArray(options)) return [];
  var out = [];
  for (var i = 0; i < options.length; i++) {
    var o = options[i];
    if (o && typeof o === "object") {
      out.push({
        value: String(o.value !== undefined ? o.value : ""),
        label: sanitizePlain(o.label !== undefined ? o.label : o.value, 80)
      });
    } else {
      var str = String(o);
      out.push({
        value: str,
        label: sanitizePlain(str, 80)
      });
    }
  }
  return out;
}

function canUseSlider(item) {
  if (!item) return false;
  if (item.type !== "int" && item.type !== "float") return false;
  return typeof item.min === "number" && typeof item.max === "number" && item.max > item.min;
}

function stepForItem(item) {
  if (item && typeof item.step === "number" && item.step > 0) return item.step;
  return item && item.type === "float" ? 0.1 : 1;
}

function formatNumericValue(val, itemType) {
  var num = Number(val);
  if (isNaN(num)) return String(val || "0");
  if (itemType === "int") return String(Math.round(num));
  return String(Math.round(num * 1000) / 1000);
}
