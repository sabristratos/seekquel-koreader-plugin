package.path = "/plugin/seekquel.koplugin/?.lua;/plugin/spec/?.lua;" .. package.path

require("stubs")

local Annotations = require("seekquel_annotations")
local Incoming = require("seekquel_incoming")
local Settings = require("seekquel_settings")
local harness = require("harness")

local check = harness.check
local step = harness.step

local DIGEST = "0f0e0d0c0b0a09080706050403020100"
local BOOK = {
    ["/body/p[1]/text().0|/body/p[1]/text().9"] = "The first",
    ["/body/p[2]/text().0|/body/p[2]/text().10"] = "The se\194\173cond",
    ["/body/p[3]/text().0|/body/p[3]/text().9"] = "The third",
}

local function entry(number, text, extra)
    local pos0 = "/body/p[" .. number .. "]/text().0"
    local item = {
        id = number,
        datetime = "2026-12-01 10:00:0" .. number,
        text = text,
        pos0 = pos0,
        pos1 = "/body/p[" .. number .. "]/text()." .. (number == 2 and 10 or 9),
    }

    for key, value in pairs(extra or {}) do
        item[key] = value
    end

    item.key = Annotations:new():identify(item)

    return item
end

local function device(answers)
    local plugin = {
        digest = DIGEST,
        settings = Settings:new(),
        annotations = Annotations:new(),
        asked = {},
        receipts = {},
        events = {},
        saved = 0,
        budget = true,
    }

    plugin.settings.store.data = {}
    plugin.settings:set("highlights_offered", true)
    plugin.settings:set("receive_highlights", true)

    plugin.ui = {
        rolling = {},
        document = {
            isXPointerInDocument = function(_, pointer)
                for range in pairs(BOOK) do
                    if range:find(pointer, 1, true) then
                        return true
                    end
                end

                return false
            end,
            getTextFromXPointers = function(_, pos0, pos1) return BOOK[pos0 .. "|" .. pos1] end,
            getPageFromXPointer = function(_, pointer) return tonumber(pointer:match("p%[(%d+)%]")) end,
        },
        view = { highlight = { saved_drawer = "underscore", saved_color = "gray" } },
        annotation = {
            annotations = {},
            addItem = function(self, item)
                table.insert(self.annotations, item)

                return #self.annotations
            end,
        },
        doc_settings = {
            saveSetting = function() end,
            flush = function() plugin.saved = plugin.saved + 1 end,
        },
        handleEvent = function(_, event) table.insert(plugin.events, event) end,
    }
    plugin.ui.bookmark = {
        removeItemByIndex = function(_, index) table.remove(plugin.ui.annotation.annotations, index) end,
    }
    plugin.api = {
        exchangeHighlights = function(_, _, keys, complete)
            table.insert(plugin.asked, { keys = keys, complete = complete })

            return table.remove(answers, 1)
        end,
        acknowledgeHighlights = function(_, _, receipt)
            table.insert(plugin.receipts, receipt)

            if plugin.receipt_fails then
                return nil
            end

            return {}
        end,
    }
    plugin.isLinked = function() return plugin.linked ~= false end
    plugin.isPaused = function() return plugin.paused == true end
    plugin.hasBudget = function() return plugin.budget end

    Incoming.attach(plugin)

    return plugin
end

local function answer(data, more)
    return { data = data, more = more == true }
end

local function unsent(plugin)
    local sent = plugin.settings:sentHighlights(DIGEST)
    local count = 0

    for _index, payload in ipairs((plugin.annotations:collect(plugin.ui.annotation.annotations))) do
        if sent[payload.external_id] ~= plugin.annotations:fingerprint(payload) then
            count = count + 1
        end
    end

    return count
end

step("A highlight from another device is drawn where it belongs")

do
    local wanted = entry(1, "The first", { note = "mine", color = "blue", chapter = "One" })
    local plugin = device({ answer({ add = { wanted } }) })
    local text = plugin:receiveHighlights(DIGEST)
    local item = plugin.ui.annotation.annotations[1]

    check("it is added once", #plugin.ui.annotation.annotations == 1, #plugin.ui.annotation.annotations)
    check("with its words, comment, colour and chapter",
        item.text == "The first" and item.note == "mine" and item.color == "blue" and item.chapter == "One", item.note)
    check("in the style this device uses", item.drawer == "underscore", item.drawer)
    check("under the key Seekquel knows it by", plugin.annotations:identify(item) == wanted.key, "another key")
    check("KOReader is told, so the page redraws", plugin.events[1].name == "AnnotationsModified", "no event")
    check("it is kept before Seekquel is told", plugin.saved == 1, plugin.saved)
    check("Seekquel is told it arrived",
        plugin.receipts[1].applied[1].status == "applied" and plugin.receipts[1].applied[1].id == 1, "no receipt")
    check("it is not sent back as new", unsent(plugin) == 0, unsent(plugin))
    check("the reader is told", text == "Added 1 highlight from your other devices.", text)
end

step("Words that are not there are never drawn")

do
    local plugin = device({ answer({ add = {
        entry(1, "Something else"),
        entry(9, "Missing page"),
        entry(3, "The third", { pos1 = "" }),
    } }) })
    local text = plugin:receiveHighlights(DIGEST)

    check("nothing is added", #plugin.ui.annotation.annotations == 0, #plugin.ui.annotation.annotations)
    check("each is reported as not placed",
        #plugin.receipts[1].applied == 3 and plugin.receipts[1].applied[1].status == "failed", "not reported")
    check("nothing is announced", text == nil, text)
    check("nothing is written", plugin.saved == 0, plugin.saved)
end

do
    local plugin = device({ answer({ add = { entry(2, "The\nsecond") } }) })
    plugin:receiveHighlights(DIGEST)
    check("line breaks and soft hyphens do not count as different words",
        #plugin.ui.annotation.annotations == 1, #plugin.ui.annotation.annotations)
end

step("A passage the reader already marked here is left alone")

do
    local plugin = device({ answer({ add = { entry(1, "The first") } }) })
    plugin.ui.annotation.annotations[1] = {
        datetime = "2026-11-01 08:00:00", drawer = "lighten", text = "The first",
        pos0 = "/body/p[1]/text().0", pos1 = "/body/p[1]/text().9", page = "/body/p[1]/text().0",
    }
    plugin:receiveHighlights(DIGEST)

    check("it is not doubled", #plugin.ui.annotation.annotations == 1, #plugin.ui.annotation.annotations)
    check("and not offered again", plugin.receipts[1].applied[1].status == "failed", plugin.receipts[1].applied[1].status)
end

step("A lost receipt does not double a highlight")

do
    local wanted = entry(1, "The first")
    local plugin = device({ answer({ add = { wanted } }), answer({ add = { wanted } }) })
    plugin.receipt_fails = true
    plugin:receiveHighlights(DIGEST)
    plugin.receipt_fails = false
    local text = plugin:receiveHighlights(DIGEST)

    check("it is there once", #plugin.ui.annotation.annotations == 1, #plugin.ui.annotation.annotations)
    check("the second pass names it as held", plugin.asked[2].keys[1] == wanted.key, "not named")
    check("the receipt goes again", plugin.receipts[2].applied[1].status == "applied", "no receipt")
    check("and nothing is announced twice", text == nil, text)
end

step("A change in Seekquel reaches the copy")

do
    local wanted = entry(1, "The first", { color = "yellow" })
    local changed = entry(1, "The first", { color = "green", note = "new" })
    local plugin = device({ answer({ add = { wanted } }), answer({ edit = { changed } }) })
    plugin:receiveHighlights(DIGEST)
    local text = plugin:receiveHighlights(DIGEST)
    local item = plugin.ui.annotation.annotations[1]

    check("the comment and colour change", item.note == "new" and item.color == "green", item.color)
    check("the change is not sent back", unsent(plugin) == 0, unsent(plugin))
    check("KOReader counts it as a note now",
        plugin.events[2].value.nb_notes_added == 1 and plugin.events[2].value.nb_highlights_added == -1, "wrong count")
    check("the reader is told", text == "Updated 1 highlight.", text)
end

do
    local wanted = entry(1, "The first")
    local changed = entry(1, "The first", { note = "theirs" })
    local plugin = device({ answer({ add = { wanted } }), answer({ edit = { changed } }) })
    plugin:receiveHighlights(DIGEST)
    plugin.ui.annotation.annotations[1].note = "written here"
    plugin:receiveHighlights(DIGEST)

    check("a change made here and not sent yet wins",
        plugin.ui.annotation.annotations[1].note == "written here", plugin.ui.annotation.annotations[1].note)
    check("and the other is not reported as applied", #plugin.receipts == 1, #plugin.receipts)
end

step("A highlight deleted in Seekquel leaves")

do
    local wanted = entry(1, "The first")
    local plugin = device({
        answer({ add = { wanted } }),
        answer({ remove = { { id = 1, key = wanted.key }, { id = 7, key = "unknown" } } }),
    })
    plugin:receiveHighlights(DIGEST)
    local text = plugin:receiveHighlights(DIGEST)

    check("it is gone", #plugin.ui.annotation.annotations == 0, #plugin.ui.annotation.annotations)
    check("one already gone is confirmed too", #plugin.receipts[2].removed == 2, #plugin.receipts[2].removed)
    check("the reader is told", text == "Removed 1 highlight you deleted in Seekquel.", text)
end

step("A long list comes in pieces")

do
    local plugin = device({
        answer({ add = { entry(1, "The first") } }, true),
        answer({ add = { entry(3, "The third") } }, false),
    })
    local text = plugin:receiveHighlights(DIGEST)

    check("both pieces are added", #plugin.ui.annotation.annotations == 2, #plugin.ui.annotation.annotations)
    check("only the first request lists what is here",
        plugin.asked[1].complete == true and plugin.asked[2].complete == false and #plugin.asked[2].keys == 0, "wrong list")
    check("they are announced together", text == "Added 2 highlights from your other devices.", text)
end

do
    local answers = {}

    for _index = 1, 50 do
        table.insert(answers, answer({}, true))
    end

    local plugin = device(answers)
    plugin:receiveHighlights(DIGEST)
    check("a server that never stops is not asked for ever", #plugin.asked == 10, #plugin.asked)
end

step("When it does not ask at all")

local function asksWhen(change)
    local plugin = device({ answer({ add = { entry(1, "The first") } }) })
    change(plugin)
    plugin:receiveHighlights(DIGEST)

    return #plugin.asked
end

check("the switch is off", asksWhen(function(p) p.settings:set("receive_highlights", false) end) == 0, "asked")
check("Seekquel does not offer it", asksWhen(function(p) p.settings:set("highlights_offered", false) end) == 0, "asked")
check("the book is a PDF", asksWhen(function(p) p.ui.rolling = nil end) == 0, "asked")
check("the book is not linked", asksWhen(function(p) p.linked = false end) == 0, "asked")
check("syncing is off for the book", asksWhen(function(p) p.paused = true end) == 0, "asked")
check("another book is open", asksWhen(function(p) p.digest = "other" end) == 0, "asked")
check("there is no time left", asksWhen(function(p) p.budget = false end) == 0, "asked")

do
    local plugin = device({})
    check("no answer changes nothing",
        plugin:receiveHighlights(DIGEST) == nil and #plugin.receipts == 0, "changed something")
end

harness.report()
