.pragma library

/*
    Pure helpers used by Config / ConfigResolver.
    Kept free of any QML or Quickshell types so they can be unit-tested with plain node.
*/

// "a.b.c" -> ["a","b","c"]; arrays are returned as a copy; anything else -> []
function splitPath(key) {
    if (Array.isArray(key))
        return key.map(String);
    if (typeof key !== "string" || key === "")
        return [];
    return key.split(".").filter(function (k) { return k !== ""; });
}

function isPlainObject(v) {
    return v !== null && typeof v === "object" && !Array.isArray(v);
}

function clone(v) {
    if (v === undefined)
        return undefined;
    return JSON.parse(JSON.stringify(v));
}

// Read a nested value. Returns `fallback` when any segment is missing.
function getPath(obj, key, fallback) {
    const keys = splitPath(key);
    let cur = obj;
    for (let i = 0; i < keys.length; ++i) {
        if (cur === undefined || cur === null)
            return fallback;
        cur = cur[keys[i]];
    }
    return (cur === undefined || cur === null) ? fallback : cur;
}

// Mutating nested set on plain objects. `value === undefined` deletes the key.
// Missing / non-object segments are replaced with {}.
function setPath(obj, key, value) {
    const keys = splitPath(key);
    if (keys.length === 0)
        return obj;

    let cur = obj;
    for (let i = 0; i < keys.length - 1; ++i) {
        const k = keys[i];
        if (!isPlainObject(cur[k]))
            cur[k] = {};
        cur = cur[k];
    }

    const last = keys[keys.length - 1];
    if (value === undefined)
        delete cur[last];
    else
        cur[last] = value;
    return obj;
}

// Deep merge: values from `over` win, `base` fills the gaps. Never mutates either input.
// Plain objects are merged recursively, everything else (arrays, scalars) is replaced.
// `null` / undefined in `over` are ignored so a half-written override can never blank a value.
function deepMerge(base, over) {
    if (!isPlainObject(base))
        return clone(over === undefined || over === null ? base : over);
    const out = clone(base);
    if (!isPlainObject(over))
        return out;

    for (const k in over) {
        const ov = over[k];
        if (ov === undefined || ov === null)
            continue;
        if (isPlainObject(ov) && isPlainObject(out[k]))
            out[k] = deepMerge(out[k], ov);
        else
            out[k] = clone(ov);
    }
    return out;
}

// Fill in only the keys that are missing from `target` (mutating). Returns true when something was added.
function fillDefaults(target, defaults) {
    let changed = false;
    for (const k in defaults) {
        const dv = defaults[k];
        if (target[k] === undefined) {
            target[k] = clone(dv);
            changed = true;
        } else if (isPlainObject(target[k]) && isPlainObject(dv)) {
            if (fillDefaults(target[k], dv))
                changed = true;
        }
    }
    return changed;
}

// Coerce `value` to the type of `current` when `value` is a string. Used so settings widgets that
// hand us text ("true", "42") still write the right type, WITHOUT turning string settings
// (an API key, a folder named "2024") into numbers.
function coerceLike(current, value) {
    if (typeof value !== "string")
        return value;
    const t = value.trim();
    if (typeof current === "boolean") {
        if (t === "true") return true;
        if (t === "false") return false;
    } else if (typeof current === "number") {
        if (t !== "" && !isNaN(Number(t)))
            return Number(t);
    }
    return value;
}

// ---- file urls -------------------------------------------------------------------------------

// "/home/u/My Pics/a#1.png" -> "file:///home/u/My%20Pics/a%231.png"
function fileUrl(path) {
    if (path === undefined || path === null)
        return "";
    let p = String(path);
    if (p === "")
        return "";
    if (p.indexOf("file://") === 0)
        return normalizeFileUrl(p);
    if (p.charAt(0) !== "/")
        return p; // not a local path (http url, qrc, ...) -> leave alone
    return "file://" + p.split("/").map(encodeURIComponent).join("/");
}

// Accepts a url (encoded or not) and returns the canonical encoded form.
function normalizeFileUrl(url) {
    let p = String(url);
    if (p.indexOf("file://") !== 0)
        return p;
    p = p.slice(7);
    let decoded = p;
    try {
        decoded = decodeURIComponent(p);
    } catch (e) {
        decoded = p; // contained a literal '%'
    }
    return "file://" + decoded.split("/").map(encodeURIComponent).join("/");
}

// "file:///home/u/My%20Pics/a.png" -> "/home/u/My Pics/a.png"
function filePath(url) {
    if (url === undefined || url === null)
        return "";
    let p = String(url);
    if (p.indexOf("file://") === 0)
        p = p.slice(7);
    try {
        return decodeURIComponent(p);
    } catch (e) {
        return p;
    }
}

function sameFile(a, b) {
    if (!a || !b)
        return false;
    return filePath(a) === filePath(b);
}
