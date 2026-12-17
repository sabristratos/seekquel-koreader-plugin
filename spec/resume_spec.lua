package.path = "/plugin/seekquel.koplugin/?.lua;/plugin/spec/?.lua;" .. package.path

local recorder = require("stubs")
local Seekquel = require("main")
local harness = require("harness")

local check = harness.check
local step = harness.step
local current_percent = 0.25
local current_progress = "place-25"
local events = {}
local pushes = 0

local plugin = Seekquel:new({
    ui = {
        document = {
            file = "/books/test.epub",
            getPageCount = function() return 100 end,
        },
        doc_settings = {
            readSetting = function() return "digest" end,
        },
        rolling = {
            getLastProgress = function() return current_progress end,
            getLastPercent = function() return current_percent end,
        },
        menu = { registerToMainMenu = function() end },
        handleEvent = function(_, event)
            table.insert(events, event)
            current_percent = event.value / 100
            current_progress = "place-" .. tostring(event.value)
        end,
    },
})

plugin.digest = "digest"
plugin.document_state = { book = { title = "Test" } }
plugin.settings:setKey("test-key")
plugin.position:reset(100)
plugin.position:settle(current_progress, current_percent)
plugin.pushNow = function() pushes = pushes + 1 end
plugin.ensureChapters = function() end
plugin.reportDeviceIfDue = function() end
plugin.loadDocument = function()
    return {
        book = { title = "Test" },
        resume = { from_percentage = 0.25, to_percentage = 0.4 },
    }
end

step("A later Seekquel place waits for the reader")

plugin:scheduleOpeningSync("digest")
recorder.scheduled[#recorder.scheduled].task()

local dialog = recorder.dialogs[#recorder.dialogs]

check("the choice is shown before anything moves or syncs",
    current_percent == 0.25 and pushes == 0, current_percent)
check("the choice explains that the file gets the closest place",
    dialog.text:find("closest place", 1, true) ~= nil, dialog.text)
check("the percentage reads as one percent sign",
    dialog.text:find("at 40%.", 1, true) ~= nil and dialog.text:find("%%", 1, true) == nil, dialog.text)

dialog.ok_callback()

check("KOReader receives a percentage jump", events[1].name == "GotoPercent" and events[1].value == 40,
    events[1] and events[1].value)

recorder.scheduled[#recorder.scheduled].task()

local _progress, percentage, covered = plugin.position:reportable()

check("the new place becomes the position sent next", percentage == 0.4, percentage)
check("the jump claims no pages as reading", covered == 0, covered)
check("the new local bookmark is sent", pushes == 1, pushes)

step("Keeping this file's place suppresses only the same offer")

current_percent = 0.25
current_progress = "place-25"
plugin.position:settle(current_progress, current_percent)
plugin:offerResume({ resume = { from_percentage = 0.25, to_percentage = 0.5 } }, true)
recorder.dialogs[#recorder.dialogs].cancel_callback()

check("the declined target is remembered", plugin.settings:dismissedResume("digest") == 0.5,
    plugin.settings:dismissedResume("digest"))
check("that target stays quiet", plugin:offerResume({ resume = { from_percentage = 0.25, to_percentage = 0.5 } }, true) == false,
    "offered")
check("a later target can be offered", plugin:offerResume({ resume = { from_percentage = 0.25, to_percentage = 0.6 } }, true) == true,
    "not offered")

step("A place another app gave by chapter opens the same share of that chapter")

plugin.settings:setDismissedResume("digest", nil)
plugin.chapters:load({
    document = {
        getPageCount = function() return 100 end,
        getToc = function()
            return {
                { title = "Cover", page = 1, depth = 1 },
                { title = "Chapter One", page = 11, depth = 1 },
                { title = "Chapter Two", page = 51, depth = 1 },
                { title = "Chapter Three", page = 91, depth = 1 },
            }
        end,
    },
})
current_percent = 0.25
current_progress = "place-25"
plugin.position:settle(current_progress, current_percent)
events = {}

local by_chapter = { resume = { from_percentage = 0.25, to_percentage = 0.55, to_chapter = 3, to_chapter_progression = 0.25, chapter_list_size = 4 } }

check("the offer is made", plugin:offerResume(by_chapter, true) == true, "not offered")
check("the offer says where in the chapter it moves",
    recorder.dialogs[#recorder.dialogs].text:find("same place in that chapter", 1, true) ~= nil,
    recorder.dialogs[#recorder.dialogs].text)

recorder.dialogs[#recorder.dialogs].ok_callback()

check("KOReader moves inside the chapter rather than to the other app's percentage",
    events[1] and events[1].name == "GotoPercent" and math.abs(events[1].value - 60) < 1e-9,
    events[1] and events[1].value)

step("A chapter place this file has already passed is not offered")

current_percent = 0.7
current_progress = "place-70"
plugin.position:settle(current_progress, current_percent)
plugin.settings:setDismissedResume("digest", nil)

check("no offer to move back",
    plugin:offerResume({ resume = { from_percentage = 0.7, to_percentage = 0.75, to_chapter = 3, to_chapter_progression = 0.25, chapter_list_size = 4 } }, true) == false,
    "offered")

step("Resume from Seekquel says where Seekquel has the book when there is nothing newer")

local function asked(state)
    plugin.loadDocument = function() return state end
    recorder.messages = {}
    plugin:resumeFromSeekquel()

    return recorder.messages[#recorder.messages] or ""
end

plugin.blockedBy = function() return false end
plugin.hasConnection = function() return true end
current_percent = 0.3366
current_progress = "place-34"
plugin.position:settle(current_progress, current_percent)

local same = asked({ book = { title = "Test", status = "reading", percentage = 0.3366 } })
check("the same place is named, not reported as missing",
    same == "Seekquel has this book at 34% too.", same)

local behind = asked({ book = { title = "Test", status = "reading", percentage = 0.2 } })
check("a place behind this file says the reader is further here",
    behind == "Seekquel has this book at 20%. You are further along here.", behind)

local finished = asked({ book = { title = "Test", status = "read", percentage = 1 } })
check("a finished book says so", finished == "Seekquel has this book as finished.", finished)

local older = asked({ book = { title = "Test", status = "reading" } })
check("an older server keeps the old answer", older == "Seekquel has no newer place for this book.", older)

local unreachable = asked(nil)
check("a failed request is not reported as nothing found",
    unreachable:find("Could not reach Seekquel", 1, true) ~= nil, unreachable)

harness.report()
