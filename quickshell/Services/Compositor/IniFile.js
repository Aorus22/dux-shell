.pragma library

// Sets keys in one section and leaves every other line, comments included, as it was
function setValues(text, section, values) {
    const lines = text === "" ? [] : text.replace(/\n$/, "").split("\n");
    const left = Object.assign({}, values);
    const header = "[" + section + "]";
    let start = lines.findIndex(line => line.trim() === header);
    if (start < 0) {
        if (lines.length > 0)
            lines.push("");
        start = lines.push(header) - 1;
    }

    let end = start + 1;
    let insertAt = end;
    for (; end < lines.length && !lines[end].trim().startsWith("["); end++) {
        const line = lines[end].trim();
        if (line !== "")
            insertAt = end + 1;
        const key = line.split("=")[0].trim();
        if (line.startsWith("#") || !(key in values))
            continue;
        lines[end] = key + "=" + values[key];
        delete left[key];
    }
    lines.splice(insertAt, 0, ...Object.keys(left).map(key => key + "=" + left[key]));
    return lines.join("\n") + "\n";
}
