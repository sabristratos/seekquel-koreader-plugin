local md5 = require("ffi/sha2").md5

local Annotations = {}
Annotations.__index = Annotations

local MAX_HIGHLIGHTS = 500
local XPOINTER_FORMAT = "xpointer"
local PDF_FORMAT = "pdf"
local KONNOTATION_THEMES = "konnotation/themes"
local KONNOTATION_PALETTE = "konnotation/palette"
local KONNOTATION_PINK = "pink"
local PINK_AS_SENT = "red"

function Annotations:new()
    return setmetatable({}, self)
end

function Annotations:collect(annotations)
    if type(annotations) ~= "table" then
        return {}, 0
    end

    local collected = {}
    local total = 0

    for _, annotation in ipairs(annotations) do
        if self:isHighlight(annotation) then
            total = total + 1

            if #collected < MAX_HIGHLIGHTS then
                table.insert(collected, self:toPayload(annotation))
            end
        end
    end

    return collected, total
end

function Annotations:fingerprint(payload)
    local parts = tostring(payload.text or "") .. "|" .. tostring(payload.note or "")

    if payload.color ~= nil then
        parts = parts .. "|" .. tostring(payload.color)
    end

    if payload.pos_format ~= nil then
        parts = parts .. "|" .. payload.pos_format .. "|" .. payload.pos0 .. "|" .. tostring(payload.pos1 or "")
    end

    if payload.highlighter ~= nil then
        parts = parts .. "|" .. payload.highlighter.name .. "|" .. payload.highlighter.style
    end

    return md5(parts)
end

function Annotations:isHighlight(annotation)
    return type(annotation) == "table"
        and annotation.drawer ~= nil
        and type(annotation.text) == "string"
        and annotation.text ~= ""
end

function Annotations:toPayload(annotation)
    local pos_format, pos0, pos1 = self:place(annotation)

    return {
        external_id = self:identify(annotation),
        text = annotation.text,
        note = annotation.note,
        chapter = annotation.chapter,
        page = tonumber(annotation.pageno),
        created_at = annotation.datetime,
        color = self:sentColor(annotation.color),
        pos_format = pos_format,
        pos0 = pos0,
        pos1 = pos1,
        highlighter = self:highlighter(annotation),
    }
end

function Annotations:sentColor(color)
    if color == KONNOTATION_PINK then
        return PINK_AS_SENT
    end

    local palette = package.loaded[KONNOTATION_PALETTE]

    if palette == nil then
        return color
    end

    local ok, slot = pcall(palette.byId, color)

    if ok and slot ~= nil and slot.key == KONNOTATION_PINK then
        return PINK_AS_SENT
    end

    return color
end

function Annotations:highlighter(annotation)
    local named = annotation.kn_label

    if type(named) ~= "table" or type(named.label) ~= "string" or named.label == "" then
        return nil
    end

    if named.drawer ~= annotation.drawer or named.color ~= annotation.color then
        return nil
    end

    if self:isOnlyTheColorName(named.label, annotation.color) then
        return nil
    end

    return { name = named.label, style = named.drawer }
end

function Annotations:isOnlyTheColorName(name, color)
    local themes = package.loaded[KONNOTATION_THEMES]
    local palette = package.loaded[KONNOTATION_PALETTE]

    if themes == nil or palette == nil then
        return true
    end

    local ok, color_name = pcall(function()
        return themes.colorName(palette.byId(color).key)
    end)

    return not ok or color_name == name
end

function Annotations:place(annotation)
    local format = type(annotation.pos0) == "table" and PDF_FORMAT or XPOINTER_FORMAT
    local start = self:anchor(annotation.pos0)

    if start == "" then
        return nil
    end

    local finish = self:anchor(annotation.pos1)

    if finish == "" then
        finish = nil
    end

    return format, start, finish
end

function Annotations:anchor(value)
    if type(value) == "string" then
        return value
    end

    if type(value) == "number" then
        return tostring(value)
    end

    if type(value) ~= "table" then
        return ""
    end

    local page = value.page or value.pageno

    if page == nil then
        return ""
    end

    return table.concat({
        tostring(page),
        tostring(value.x or ""),
        tostring(value.y or ""),
    }, ",")
end

function Annotations:identify(annotation)
    local anchor = self:anchor(annotation.pos0)

    if anchor == "" then
        anchor = self:anchor(annotation.page)
    end

    if anchor == "" then
        anchor = self:anchor(annotation.pageno)
    end

    return md5(tostring(annotation.datetime or "") .. "|" .. anchor)
end

return Annotations
