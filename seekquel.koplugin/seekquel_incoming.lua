local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local _ = require("gettext")
local T = require("ffi/util").template

local Incoming = {}

local MAX_ROUNDS = 10
local DEFAULT_DRAWER = "lighten"
local APPLIED = "applied"
local FAILED = "failed"
local SOFT_HYPHEN = "\194\173"
local NO_BREAK_SPACE = "\194\160"

local function comparable(text)
    return (tostring(text or ""):gsub(SOFT_HYPHEN, ""):gsub(NO_BREAK_SPACE, ""):gsub("%s+", ""))
end

local function filled(value)
    if type(value) == "string" and value ~= "" then
        return value
    end

    return nil
end

function Incoming.sameWords(first, second)
    local a, b = comparable(first), comparable(second)

    return a ~= "" and a == b
end

local Methods = {}

function Methods:receivesHighlights()
    return self.settings:isEnabled("highlights_offered", false)
        and self.settings:isEnabled("receive_highlights", false)
        and self.ui.rolling ~= nil
        and self.ui.annotation ~= nil
        and type(self.ui.annotation.annotations) == "table"
end

function Methods:heldHighlightKeys()
    local keys = {}

    for _index, annotation in ipairs(self.ui.annotation.annotations) do
        if self.annotations:isHighlight(annotation) then
            table.insert(keys, self.annotations:identify(annotation))
        end
    end

    return keys
end

function Methods:highlightIndex(key)
    for index, annotation in ipairs(self.ui.annotation.annotations) do
        if self.annotations:isHighlight(annotation) and self.annotations:identify(annotation) == key then
            return index
        end
    end

    return nil
end

function Methods:hasHighlightAt(entry)
    for _index, annotation in ipairs(self.ui.annotation.annotations) do
        if self.annotations:isHighlight(annotation) then
            local same_place = annotation.pos0 == entry.pos0 and annotation.pos1 == entry.pos1

            if same_place then
                return true
            end

            if Incoming.sameWords(annotation.text, entry.text)
                and self.ui.document:getPageFromXPointer(annotation.pos0) == self.ui.document:getPageFromXPointer(entry.pos0) then
                return true
            end
        end
    end

    return false
end

function Methods:wordsAreThere(entry)
    local document = self.ui.document

    if filled(entry.pos0) == nil or filled(entry.pos1) == nil then
        return false
    end

    if not document:isXPointerInDocument(entry.pos0) or not document:isXPointerInDocument(entry.pos1) then
        return false
    end

    return Incoming.sameWords(document:getTextFromXPointers(entry.pos0, entry.pos1), entry.text)
end

function Methods:addHighlight(entry)
    local item = {
        page = entry.pos0,
        pos0 = entry.pos0,
        pos1 = entry.pos1,
        text = entry.text,
        datetime = entry.datetime,
        drawer = self.ui.view.highlight.saved_drawer or DEFAULT_DRAWER,
        color = filled(entry.color) or self.ui.view.highlight.saved_color,
        note = filled(entry.note),
        chapter = filled(entry.chapter),
    }
    local index = self.ui.annotation:addItem(item)
    local change = { item, index_modified = index }

    change[item.note and "nb_notes_added" or "nb_highlights_added"] = 1
    self.ui:handleEvent(Event:new("AnnotationsModified", change))

    return item
end

function Methods:editHighlight(entry, index)
    local item = self.ui.annotation.annotations[index]
    local had_note = filled(item.note) ~= nil
    local change = { item, index_modified = index }

    item.text = filled(entry.text) or item.text
    item.color = filled(entry.color) or item.color
    item.note = filled(entry.note)

    if had_note ~= (item.note ~= nil) then
        change.nb_notes_added = had_note and -1 or 1
        change.nb_highlights_added = had_note and 1 or -1
    end

    self.ui:handleEvent(Event:new("AnnotationsModified", change))

    return item
end

function Methods:highlightIsUnsent(digest, annotation)
    if not self.settings:isEnabled("send_highlights", true) then
        return false
    end

    local payload = self.annotations:toPayload(annotation)

    return self.settings:sentHighlights(digest)[payload.external_id] ~= self.annotations:fingerprint(payload)
end

function Methods:markHighlightSent(digest, annotation)
    local payload = self.annotations:toPayload(annotation)

    self.settings:markHighlightsSent(digest, {
        [payload.external_id] = self.annotations:fingerprint(payload),
    })
end

function Methods:applyIncomingHighlights(digest, answer)
    local receipt = { applied = {}, removed = {} }
    local counts = { added = 0, changed = 0, removed = 0 }

    local acknowledge = function(entry, status)
        table.insert(receipt.applied, { id = entry.id, status = status })
    end

    for _index, entry in ipairs(answer.add or {}) do
        if self:highlightIndex(entry.key) ~= nil then
            acknowledge(entry, APPLIED)
        elseif not self:wordsAreThere(entry) or self:hasHighlightAt(entry) then
            acknowledge(entry, FAILED)
        else
            self:markHighlightSent(digest, self:addHighlight(entry))
            acknowledge(entry, APPLIED)
            counts.added = counts.added + 1
        end
    end

    for _index, entry in ipairs(answer.edit or {}) do
        local index = self:highlightIndex(entry.key)

        if index ~= nil and not self:highlightIsUnsent(digest, self.ui.annotation.annotations[index]) then
            self:markHighlightSent(digest, self:editHighlight(entry, index))
            acknowledge(entry, APPLIED)
            counts.changed = counts.changed + 1
        end
    end

    for _index, entry in ipairs(answer.remove or {}) do
        local index = self:highlightIndex(entry.key)

        if index ~= nil then
            self.ui.bookmark:removeItemByIndex(index)
            counts.removed = counts.removed + 1
        end

        table.insert(receipt.removed, entry.id)
    end

    return receipt, counts
end

function Methods:keepIncomingHighlights()
    local doc_settings = self.ui.doc_settings

    doc_settings:saveSetting("annotations", self.ui.annotation.annotations)
    doc_settings:flush()
    UIManager:setDirty(self.ui.view.dialog or "all", "ui")
end

function Methods:incomingHighlightsText(counts)
    local lines = {}

    if counts.added == 1 then
        table.insert(lines, _("Added 1 highlight from your other devices."))
    elseif counts.added > 1 then
        table.insert(lines, T(_("Added %1 highlights from your other devices."), tostring(counts.added)))
    end

    if counts.changed == 1 then
        table.insert(lines, _("Updated 1 highlight."))
    elseif counts.changed > 1 then
        table.insert(lines, T(_("Updated %1 highlights."), tostring(counts.changed)))
    end

    if counts.removed == 1 then
        table.insert(lines, _("Removed 1 highlight you deleted in Seekquel."))
    elseif counts.removed > 1 then
        table.insert(lines, T(_("Removed %1 highlights you deleted in Seekquel."), tostring(counts.removed)))
    end

    if #lines == 0 then
        return nil
    end

    return table.concat(lines, "\n")
end

function Methods:receiveHighlights(digest)
    if self.digest ~= digest or not self:isLinked() or self:isPaused() or not self:receivesHighlights() then
        return nil
    end

    local total = { added = 0, changed = 0, removed = 0 }
    local keys = self:heldHighlightKeys()
    local complete = true

    for _round = 1, MAX_ROUNDS do
        if not self:hasBudget() then
            break
        end

        local answer = self.api:exchangeHighlights(digest, keys, complete)

        if type(answer) ~= "table" or type(answer.data) ~= "table" then
            break
        end

        local ok, receipt, counts = pcall(self.applyIncomingHighlights, self, digest, answer.data)

        if not ok then
            logger.warn("Seekquel: could not add the highlights", receipt)

            break
        end

        if counts.added + counts.changed + counts.removed > 0 then
            self:keepIncomingHighlights()
        end

        for name, count in pairs(counts) do
            total[name] = total[name] + count
        end

        if #receipt.applied + #receipt.removed > 0
            and self.api:acknowledgeHighlights(digest, receipt) == nil then
            break
        end

        if answer.more ~= true then
            break
        end

        keys, complete = {}, false
    end

    return self:incomingHighlightsText(total)
end

function Incoming.attach(plugin)
    for name, value in pairs(Methods) do
        plugin[name] = value
    end
end

return Incoming
