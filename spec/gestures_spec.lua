package.path = "/plugin/seekquel.koplugin/?.lua;/plugin/spec/?.lua;" .. package.path

local recorder = require("stubs")
local harness = require("harness")
local dkjson = require("dkjson")

local server = { routes = {}, calls = {} }

local function answerRequest(request)
    local path = request.url:match("/koreader(/[^?]*)")
    local body = nil

    if request.source ~= nil then
        local chunk = request.source()

        body = chunk and dkjson.decode(chunk) or nil
    end

    local key = request.method .. " " .. tostring(path)
    table.insert(server.calls, { key = key, body = body })

    local route = server.routes[key]

    if route == nil then
        return nil, "closed"
    end

    local status, answer = route(body)

    if status == nil then
        return nil, "timeout"
    end

    if answer ~= nil then
        request.sink(dkjson.encode(answer))
    end

    return 1, status
end

package.loaded["socket.http"] = { request = answerRequest }
package.loaded["ssl.https"] = { request = answerRequest }

local Seekquel = require("main")

local check = harness.check
local step = harness.step

local DIGEST = "0f0e0d0c0b0a09080706050403020100"
local SETTINGS_DIR = os.getenv("HARNESS_SETTINGS_DIR") or "/tmp/koreader"

os.execute("mkdir -p " .. SETTINGS_DIR)
os.remove(SETTINGS_DIR .. "/seekquel.lua")

local function build(opened, linked)
    local plugin = Seekquel:new({
        ui = {
            menu = { registerToMainMenu = function() end },
            document = opened and { file = "/books/toll-the-hounds.epub" } or nil,
        },
    })

    if opened then
        plugin.digest = DIGEST
    end

    if linked then
        plugin.document_state = { book = { title = "Toll the Hounds", status = "reading" } }
    end

    plugin.settings:set("show_reading_summary", false)

    return plugin
end

local function lastMessage()
    return recorder.messages[#recorder.messages]
end

local function saidSomething()
    local before = #recorder.messages

    return function()
        return #recorder.messages > before
    end
end

step("Every registered action is one KOReader can actually fire")

do
    build(false, false)

    local expected = {
        "seekquel_sync_now",
        "seekquel_sync_status",
        "seekquel_todays_reading",
        "seekquel_resume",
        "seekquel_set_status",
        "seekquel_post_update",
        "seekquel_how_it_felt",
    }

    for _index, name in ipairs(expected) do
        local action = recorder.actions[name]

        check(name .. " is registered", action ~= nil)

        if action ~= nil then
            check(name .. " has a handler", type(Seekquel["on" .. tostring(action.event)]) == "function", action.event)
            check(name .. " carries a title", type(action.title) == "string" and action.title ~= "")
        end
    end
end

step("The status action offers the same four statuses as the menu")

do
    local action = recorder.actions["seekquel_set_status"]

    check("it is a value-carrying action", action.category == "string", action.category)
    check("four statuses are offered", #action.args == 4, #action.args)
    check("each value has a label", #action.args == #action.toggle, #action.toggle)
    check("the first value is the first status", action.args[1] == "want_to_read", action.args[1])
    check("the last value is the last status", action.args[4] == "did_not_finish", action.args[4])
    check("labels are human words", action.toggle[4] == "Did not finish", action.toggle[4])
end

step("A gesture with no book open says so instead of doing nothing")

do
    local plugin = build(false, false)

    for _index, fire in ipairs({ "onSeekquelTodaysReading", "onSeekquelResume", "onSeekquelSetStatus" }) do
        local spoke = saidSomething()
        local handled = plugin[fire](plugin, "read")

        check(fire .. " answers the reader", spoke(), fire)
        check(fire .. " names the missing book", lastMessage() == "Open a book first.", lastMessage())
        check(fire .. " consumes the event", handled == true)
    end
end

step("A gesture on a file the catalogue has not placed says why")

do
    local plugin = build(true, false)

    plugin:onSeekquelSetStatus("read")

    check(
        "the reader is told the file is not linked",
        lastMessage() == "Nothing is sent for this book until you tell Seekquel which book it is.",
        lastMessage()
    )
end

step("Sync status answers from anywhere, with no book and no network")

do
    local plugin = build(false, false)
    local spoke = saidSomething()

    check("it consumes the event", plugin:onSeekquelSyncStatus() == true)
    check("it answers the reader", spoke())
end

step("The status gesture carries its value through to the status it names")

do
    local plugin = build(true, true)
    local recorded = nil

    plugin.setStatus = function(_self, status, label)
        recorded = { status = status, label = label }
    end

    plugin:onSeekquelSetStatus("did_not_finish")

    check("the chosen status is the one saved", recorded ~= nil and recorded.status == "did_not_finish", recorded and recorded.status)
    check("its label comes from the same list", recorded ~= nil and recorded.label == "Did not finish", recorded and recorded.label)

    recorded = nil
    plugin:onSeekquelSetStatus("nonsense")

    check("a value the add-on does not know saves nothing", recorded == nil)
end

step("A repeated sync gesture does not start a second run")

do
    local plugin = build(true, true)
    local runs = 0

    plugin.pushNow = function(_self, _asked_for, _leaving, _continuing, _prepared, completed)
        runs = runs + 1

        if completed ~= nil then
            completed(true)
        end
    end

    plugin:onSeekquelSyncNow()
    plugin:onSeekquelSyncNow()
    plugin:onSeekquelSyncNow()

    check("only the first gesture ran", runs == 1, runs)

    plugin.manual_sync_at = os.time() - 10
    plugin:onSeekquelSyncNow()

    check("a later gesture runs again", runs == 2, runs)
end

step("A run that never completes leaves the next gesture free")

do
    local plugin = build(true, true)
    local runs = 0

    plugin.pushNow = function()
        runs = runs + 1
    end

    plugin:onSeekquelSyncNow()
    plugin:onSeekquelSyncNow()

    check("both gestures ran", runs == 2, runs)
end

step("A sync of a file the catalogue has not placed says so instead of claiming success")

do
    local plugin = build(true, false)

    plugin.document_state = { book = nil }
    plugin.pushNow = function(_self, _asked_for, _leaving, _continuing, _prepared, completed)
        completed(true)
    end

    plugin:onSeekquelSyncNow()

    local message = lastMessage()

    check("it does not report a completed sync", message ~= nil and not message:find("Sync complete", 1, true), message)
    check("it asks which book this is", message ~= nil and message:find("which book it is", 1, true) ~= nil, message)
end

step("A sync whose book lookup never answered does not call the book unlinked")

do
    local plugin = build(true, false)

    plugin.pushNow = function(_self, _asked_for, _leaving, _continuing, _prepared, completed)
        completed(false)
    end

    plugin:onSeekquelSyncNow()

    local message = lastMessage()

    check("it does not ask which book this is", message ~= nil and message:find("which book it is", 1, true) == nil, message)
    check("it says reading is still waiting", message == "Some reading is still waiting to sync.", message)
end

step("A sync of a linked book still reports success")

do
    local plugin = build(true, true)

    plugin.pushNow = function(_self, _asked_for, _leaving, _continuing, _prepared, completed)
        completed(true)
    end

    plugin:onSeekquelSyncNow()

    check("it reports a completed sync", lastMessage() == "Sync complete.", lastMessage())
end

step("A book put on hold in KOReader is paused in Seekquel")

do
    local plugin = build(true, true)
    local sent = {}

    plugin.ui.doc_settings = {
        readSetting = function(_self, key)
            if key == "summary" then
                return { status = "abandoned" }
            end
        end,
    }
    plugin.hasBudget = function()
        return true
    end
    plugin.recordStatusMark = function() end
    plugin.api.setStatus = function(_self, _digest, status)
        table.insert(sent, status)

        return { book = { status = status } }
    end

    check("on hold reads as paused", plugin:documentStatus() == "paused", plugin:documentStatus())

    plugin.settings:markStatus(DIGEST, "reading")
    plugin:sendStatusChange(DIGEST)

    check("putting it on hold sends paused", sent[1] == "paused", sent[1])

    sent = {}
    plugin.settings:markStatus(DIGEST, "did_not_finish")
    plugin:sendStatusChange(DIGEST)

    check("a book already on hold before the update sends nothing", #sent == 0, #sent)
    check("and is remembered as paused from now on", plugin.settings:lastStatus(DIGEST) == "paused", plugin.settings:lastStatus(DIGEST))
end

step("A star rating given in KOReader reaches Seekquel without overwriting one set there")

do
    local plugin = build(true, true)
    local sent = {}
    local device_rating = 4

    plugin.ui.doc_settings = {
        readSetting = function(_self, key)
            if key == "summary" then
                return { status = "reading", rating = device_rating }
            end
        end,
    }
    plugin.hasBudget = function()
        return true
    end
    plugin.api.setRating = function(_self, _digest, rating)
        table.insert(sent, rating)

        return { book = { rating = rating } }
    end

    check("a whole star is read from the device", plugin:documentRating() == 4, plugin:documentRating())

    plugin.document_state = { book = { rating = nil } }
    plugin:sendRatingChange(DIGEST)

    check("a first rating on a book Seekquel has none for is sent", sent[1] == 4, sent[1])

    sent = {}
    plugin:sendRatingChange(DIGEST)

    check("the same rating is not sent twice", #sent == 0, #sent)

    device_rating = 5
    plugin:sendRatingChange(DIGEST)

    check("a changed rating is sent", sent[1] == 5, sent[1])

    sent = {}
    plugin.settings:markRating(DIGEST, nil)
    plugin.document_state = { book = { rating = 4.3 } }
    plugin:sendRatingChange(DIGEST)

    check("a first sight never overwrites a rating Seekquel already holds", #sent == 0, #sent)
    check("and is remembered so only a later change is sent", plugin.settings:lastRating(DIGEST) == 5, plugin.settings:lastRating(DIGEST))

    device_rating = nil
    plugin:sendRatingChange(DIGEST)

    check("a star taken away on the device clears nothing in Seekquel", #sent == 0, #sent)

    device_rating = 0
    check("zero stars is no rating", plugin:documentRating() == nil, plugin:documentRating())
end

step("A change made while Seekquel is not syncing the book stays pending until it is")

do
    local plugin = build(true, true)
    local calls = 0
    local paused = true
    local device_status = "complete"
    local device_rating = 4

    plugin.ui.doc_settings = {
        readSetting = function(_self, key)
            if key == "summary" then
                return { status = device_status, rating = device_rating }
            end
        end,
    }
    plugin.hasBudget = function()
        return true
    end
    plugin.recordStatusMark = function() end
    plugin.api.setStatus = function(_self, _digest, status)
        calls = calls + 1

        return { book = { status = status, device_sync_paused = paused } }, paused
    end
    plugin.api.setRating = function(_self, _digest, rating)
        calls = calls + 1

        return { book = { rating = rating, device_sync_paused = paused } }, paused
    end

    plugin.document_state = { book = { rating = nil, device_sync_paused = false } }
    plugin.settings:markStatus(DIGEST, "reading")
    plugin.settings:markRating(DIGEST, 2)

    plugin:sendStatusChange(DIGEST)
    check("a status the server discarded is not recorded as seen",
        plugin.settings:lastStatus(DIGEST) == "reading", plugin.settings:lastStatus(DIGEST))

    plugin.document_state = { book = { rating = nil, device_sync_paused = false } }
    plugin:sendRatingChange(DIGEST)
    check("a rating the server discarded is not recorded as seen",
        plugin.settings:lastRating(DIGEST) == 2, plugin.settings:lastRating(DIGEST))

    check("both were tried once", calls == 2, calls)

    plugin:sendStatusChange(DIGEST)
    plugin:sendRatingChange(DIGEST)
    check("once the book is known to be switched off nothing more is sent for it",
        calls == 2, calls)

    check("the switched-off state is remembered for the book",
        plugin.settings:isSyncPaused(DIGEST) == true, tostring(plugin.settings:isSyncPaused(DIGEST)))

    paused = false
    plugin.document_state = { book = { rating = nil, device_sync_paused = false } }
    plugin:sendStatusChange(DIGEST)
    plugin:sendRatingChange(DIGEST)

    check("after it is switched back on the pending status is sent",
        plugin.settings:lastStatus(DIGEST) == "read", plugin.settings:lastStatus(DIGEST))
    check("and so is the pending rating", plugin.settings:lastRating(DIGEST) == 4,
        plugin.settings:lastRating(DIGEST))
    check("and the remembered state is cleared", plugin.settings:isSyncPaused(DIGEST) == false,
        tostring(plugin.settings:isSyncPaused(DIGEST)))
end

step("The file details wait while Seekquel is not syncing the book")

do
    local plugin = build(true, true)
    local pushed = 0

    plugin.metadata_reader = {
        collect = function()
            return { title = "Toll the Hounds" }
        end,
    }
    plugin.api.pushMetadata = function()
        pushed = pushed + 1

        return { details_stored = true, book = { device_sync_paused = false } }
    end

    plugin.document_state = { book = { device_sync_paused = true } }
    plugin:sendFileMetadata()

    check("nothing is collected or sent for a switched-off book", pushed == 0, pushed)
    check("and they stay unsent", plugin.settings:hasSentDetails(DIGEST) == false,
        tostring(plugin.settings:hasSentDetails(DIGEST)))

    plugin.document_state = { book = { device_sync_paused = false } }
    plugin:sendFileMetadata()

    check("they go once it is switched back on", pushed == 1, pushed)
    check("and are then marked sent", plugin.settings:hasSentDetails(DIGEST) == true,
        tostring(plugin.settings:hasSentDetails(DIGEST)))
end

step("Switching syncing for a book says why when it cannot be done")

do
    local plugin = build(true, true)
    local requested = 0

    plugin.settings:setKey("KEY")

    local spoke = saidSomething()

    plugin.api.setSyncPaused = function()
        requested = requested + 1

        return nil, 404
    end

    plugin:setSyncPaused(true)

    check("an older server is named as the reason", spoke() and lastMessage():find("cannot switch syncing", 1, true) ~= nil,
        lastMessage())
    check("and the book is not marked as switched off", plugin.settings:isSyncPaused(DIGEST) == false,
        tostring(plugin.settings:isSyncPaused(DIGEST)))

    plugin.api.setSyncPaused = function()
        return nil, nil
    end

    plugin:setSyncPaused(true)

    check("an unreachable server is a connection problem", lastMessage():find("connection", 1, true) ~= nil,
        lastMessage())

    plugin.canReachNetwork = function()
        return false
    end
    plugin.api.setSyncPaused = function()
        requested = requested + 1

        return {}, 200
    end

    local before = requested
    local spoke_offline = saidSomething()

    plugin:setSyncPaused(true)

    check("with no way to connect it says so rather than doing nothing", spoke_offline(), "silent")
    check("and asks the server nothing", requested == before, requested)
end

local PAUSED_TEXT = "Syncing is switched off for this book in Seekquel, so nothing is kept for it."
local PAUSED_UNCONFIRMED_TEXT = "Syncing may be switched off for this book in Seekquel. Connect to check."
local PAUSED_REMINDER_TEXT = "Seekquel is not syncing this book. You switched it off."
local NOT_LINKED_TEXT = "Nothing is sent for this book until you tell Seekquel which book it is."
local LOOKUP = "GET /documents/" .. DIGEST
local POSITION = "PUT /syncs/progress"
local STATUS_WRITE = "PUT /documents/" .. DIGEST .. "/status"
local RATING_WRITE = "PUT /documents/" .. DIGEST .. "/rating"
local SYNC_SWITCH = "PUT /documents/" .. DIGEST .. "/sync"
local DISCARDED = { data = { book = { device_sync_paused = true } }, paused = true }

local function connected(document_state)
    local plugin = build(true, false)

    plugin.settings.store.data = {}
    plugin.settings:setKey("KEY")
    plugin.settings:set("show_reading_summary", false)
    plugin.settings:markDetailsSent(DIGEST)
    plugin.document_state = document_state
    plugin.position:reset(100)
    plugin.position:settle("place-25", 0.25)
    plugin.ensureChapters = function() end
    plugin.reportDeviceIfDue = function() end
    plugin.ui.rolling = {
        getLastProgress = function() return "place-25" end,
        getLastPercent = function() return 0.25 end,
    }

    server.routes = {}
    server.calls = {}

    return plugin
end

local function serve(key, handler)
    server.routes[key] = handler
end

local function asked(key)
    local count = 0

    for _index, call in ipairs(server.calls) do
        if call.key == key then
            count = count + 1
        end
    end

    return count
end

local function askedAt(key)
    for index, call in ipairs(server.calls) do
        if call.key == key then
            return index
        end
    end

    return nil
end

local function bodyOf(key)
    for _index, call in ipairs(server.calls) do
        if call.key == key then
            return call.body
        end
    end

    return nil
end

local function unreachable()
    return nil
end

local function answers(status, body)
    return function()
        return status, body
    end
end

local function pausedBook()
    return { title = "Toll the Hounds", device_sync_paused = true }
end

local function syncingBook()
    return { title = "Toll the Hounds", device_sync_paused = false }
end

local function saidSince(before, text)
    for index = before + 1, #recorder.messages do
        if recorder.messages[index] == text then
            return true
        end
    end

    return false
end

step("Opening the Seekquel menu on a poor connection does not stop the next tap")

do
    local plugin = connected({ book = syncingBook() })

    serve(LOOKUP, unreachable)
    plugin:menuItems()

    check("the menu looked the book up", asked(LOOKUP) == 1, asked(LOOKUP))
    check("a lookup that timed out does not mark the server unreachable",
        plugin.settings:isUnreachable() == false, tostring(plugin.settings:isUnreachable()))

    serve(STATUS_WRITE, answers(200, DISCARDED))
    plugin:setStatus("read", "Read")

    check("the next Mark as tap still reaches Seekquel", asked(STATUS_WRITE) == 1, asked(STATUS_WRITE))
    check("a status Seekquel discarded says nothing was kept", lastMessage() == PAUSED_TEXT, lastMessage())
    check("and the book is remembered as switched off", plugin.settings:isSyncPaused(DIGEST) == true,
        tostring(plugin.settings:isSyncPaused(DIGEST)))

    serve(RATING_WRITE, answers(200, DISCARDED))
    plugin:setRating(3, "Rated 3 stars.")

    check("a rating Seekquel discarded says the same", lastMessage() == PAUSED_TEXT, lastMessage())
end

step("The menu and Sync status ask Seekquel at most once a minute")

do
    local plugin = connected({ book = syncingBook() })

    serve(LOOKUP, answers(200, { data = { book = pausedBook() } }))
    plugin:menuItems()

    check("the first opening asks", asked(LOOKUP) == 1, asked(LOOKUP))

    local status = plugin:syncStatusText()

    check("Sync status right after it does not ask again", asked(LOOKUP) == 1, asked(LOOKUP))
    check("and states the answer as confirmed", status:find(PAUSED_TEXT, 1, true) ~= nil, status)

    plugin.document_checked_at = os.time() - 61
    plugin:menuItems()

    check("a minute later the menu asks again", asked(LOOKUP) == 2, asked(LOOKUP))
end

step("A book switched off in Seekquel says so when it opens")

do
    local plugin = connected({ book = syncingBook() })

    serve(LOOKUP, answers(200, { data = { book = pausedBook() } }))
    serve(POSITION, answers(200, {}))

    local before = #recorder.messages

    plugin:scheduleOpeningSync(DIGEST)
    recorder.scheduled[#recorder.scheduled].task()

    check("the reader is reminded once Seekquel answers", saidSince(before, PAUSED_REMINDER_TEXT), lastMessage())

    plugin = connected({ book = pausedBook() })
    plugin.settings:markSyncPaused(DIGEST, true)
    serve(LOOKUP, unreachable)

    before = #recorder.messages
    plugin:scheduleOpeningSync(DIGEST)
    recorder.scheduled[#recorder.scheduled].task()

    check("a book opened without an answer gets no reminder", not saidSince(before, PAUSED_REMINDER_TEXT),
        lastMessage())
end

step("Sync now on a switched-off book says nothing was kept")

do
    local plugin = connected({ book = syncingBook() })

    serve(POSITION, answers(200, {}))
    serve(LOOKUP, answers(200, { data = { book = pausedBook() } }))

    plugin:onSeekquelSyncNow()

    check("it names the switch rather than a summary", lastMessage() == PAUSED_TEXT, lastMessage())
    check("it looks the book up once", asked(LOOKUP) == 1, asked(LOOKUP))
    check("after the position is sent", (askedAt(POSITION) or 0) < (askedAt(LOOKUP) or 0),
        tostring(askedAt(POSITION)) .. " then " .. tostring(askedAt(LOOKUP)))
end

step("Sync now without an answer from Seekquel does not claim the book is off")

do
    local plugin = connected({ book = pausedBook() })

    plugin.settings:markSyncPaused(DIGEST, true)
    serve(POSITION, answers(200, {}))
    serve(LOOKUP, unreachable)

    plugin:onSeekquelSyncNow()

    check("it says syncing may be off", lastMessage() == PAUSED_UNCONFIRMED_TEXT, lastMessage())
    check("and the lookup that failed leaves later taps free", plugin.settings:isUnreachable() == false,
        tostring(plugin.settings:isUnreachable()))
end

step("Only Sync now looks the book up, and only once")

do
    local plugin = connected({ book = syncingBook() })

    serve(POSITION, answers(200, {}))
    serve(LOOKUP, answers(200, { data = { book = syncingBook() } }))

    plugin:pushNow(true)

    check("a follow-up push after a resume offer asks nothing", asked(LOOKUP) == 0, asked(LOOKUP))

    plugin = connected({ book = nil })
    serve(POSITION, answers(200, {}))
    serve(LOOKUP, answers(200, { data = { book = dkjson.null } }))

    plugin:onSeekquelSyncNow()

    check("a file that is not linked is looked up once, not twice", asked(LOOKUP) == 1, asked(LOOKUP))
    check("and the reader is asked which book it is", lastMessage() == NOT_LINKED_TEXT, lastMessage())
end

step("Switching syncing back on sends the current place at once")

do
    local plugin = connected({ book = pausedBook() })

    plugin.settings:markSyncPaused(DIGEST, true)
    plugin.pushed_progress = "place-25"

    serve(SYNC_SWITCH, answers(200, { data = { book = syncingBook() } }))
    serve(POSITION, answers(200, {}))

    plugin:setSyncPaused(false)

    local sent = bodyOf(SYNC_SWITCH)

    check("Seekquel is asked to switch it back on", sent ~= nil and sent.paused == false, sent and tostring(sent.paused))
    check("the reader is told", lastMessage() == "Seekquel is syncing this book again.", lastMessage())
    check("the place already sent is sent again", asked(POSITION) == 1, asked(POSITION))
    check("and becomes the place sent", plugin.pushed_progress == "place-25", plugin.pushed_progress)
    check("the stored switch is cleared", plugin.settings:isSyncPaused(DIGEST) == false,
        tostring(plugin.settings:isSyncPaused(DIGEST)))
    check("and the book reads as syncing", plugin:isPaused() == false, tostring(plugin:isPaused()))
end

step("Switching syncing for a file Seekquel no longer links says so")

do
    local plugin = connected({ book = syncingBook() })

    serve(SYNC_SWITCH, answers(409, { error = "document_not_linked" }))
    serve(LOOKUP, answers(200, { data = { book = dkjson.null } }))

    plugin:setSyncPaused(true)

    check("the reader is asked which book it is", lastMessage() == NOT_LINKED_TEXT, lastMessage())
    check("the book is looked up again", asked(LOOKUP) == 1, asked(LOOKUP))
    check("and no longer reads as linked", plugin:isLinked() == false, tostring(plugin:isLinked()))
end


step("Reading time is held back for a lasting refusal and sent again after a passing one")

do
    local SESSIONS = "POST /sessions"
    local Stats = require("seekquel_stats")
    local expected_tries = { [403] = 1, [404] = 1, [408] = 2, [409] = 2, [422] = 1, [429] = 2, [500] = 2 }

    for status, tries in pairs(expected_tries) do
        local plugin = connected({ book = syncingBook() })

        plugin.readingDays = function()
            return { { date = "2026-12-21", seconds = 1200, pages = 30 } }, Stats.OK
        end

        serve(POSITION, answers(200, {}))
        serve(LOOKUP, answers(200, { data = { book = syncingBook() } }))
        serve(SESSIONS, answers(status, { error = "refused" }))
        plugin:pushNow(true)

        serve(SESSIONS, answers(200, { data = {} }))
        plugin.api:clearBackoff()
        plugin:onSeekquelSyncNow()

        check("after a " .. status .. " the days are sent " .. tries .. " time(s)", asked(SESSIONS) == tries,
            asked(SESSIONS))
    end
end

step("A key Seekquel no longer accepts disconnects the device and says so")

do
    local plugin = connected({ book = syncingBook() })
    local DISCONNECTED_TEXT = "Disconnected from Seekquel. Connect again from the Seekquel menu."

    serve(STATUS_WRITE, answers(401, { error = "unauthorized" }))
    plugin.settings:markHistoryRefused("another-book", "fingerprint")

    local answer = plugin.api:setStatus(DIGEST, "read")
    local messages = #recorder.messages

    check("nothing is recorded as sent", answer == nil, tostring(answer))
    check("the dead key is forgotten", plugin.settings:isConnected() == false, tostring(plugin.settings:isConnected()))
    check("the reader is told", lastMessage() == DISCONNECTED_TEXT, lastMessage())
    check("what was held back is cleared, so it is sent after connecting again",
        plugin.settings:refusedHistory("another-book") == nil, tostring(plugin.settings:refusedHistory("another-book")))

    plugin.api:setStatus(DIGEST, "read")

    check("a second refusal with no key says nothing more", #recorder.messages == messages, #recorder.messages)
end

step("A finish is kept until Seekquel has it")

do
    local NetworkMgr = require("ui/network/manager")
    local FINISHED_AT_PLACE = 0.98
    local HOUR = 3600

    local function answered(book, file_place)
        book.device_sync_paused = book.device_sync_paused or false

        return answers(200, { data = { percentage = file_place or FINISHED_AT_PLACE, book = book } })
    end

    local function offline(task)
        NetworkMgr.isConnected = function() return false end
        task()
        NetworkMgr.isConnected = function() return true end
    end

    local function waiting(plugin)
        return #plugin.settings:pendingFinishes()
    end

    local function finishedOffline(document_state)
        local plugin = connected(document_state)

        offline(function()
            plugin:onEndOfBook()
        end)

        return plugin
    end

    local plugin = finishedOffline({ book = syncingBook() })

    check("nothing is sent without a connection", #server.calls == 0, #server.calls)
    check("the finish waits on the device", waiting(plugin) == 1, waiting(plugin))

    offline(function()
        plugin:onEndOfBook()
    end)
    check("turning past the end twice keeps one finish", waiting(plugin) == 1, waiting(plugin))

    serve(POSITION, answers(200, {}))
    serve(LOOKUP, answered({ status = "reading", status_changed_at = os.time() - HOUR }))
    serve(STATUS_WRITE, answered({ status = "read" }))
    plugin:onNetworkConnected()

    check("connecting sends it", asked(STATUS_WRITE) == 1, asked(STATUS_WRITE))
    check("as read", bodyOf(STATUS_WRITE).status == "read", bodyOf(STATUS_WRITE).status)
    check("after the place", (askedAt(POSITION) or 0) < (askedAt(STATUS_WRITE) or 0), askedAt(STATUS_WRITE))
    check("the open book reads as finished", plugin:book().status == "read", plugin:book().status)
    check("and nothing waits", waiting(plugin) == 0, waiting(plugin))

    plugin:pushNow()
    check("it is not sent twice", asked(STATUS_WRITE) == 1, asked(STATUS_WRITE))

    plugin = finishedOffline(nil)
    plugin.digest = nil
    plugin.ui.document = nil
    serve(LOOKUP, answered({ status = "reading", status_changed_at = os.time() - HOUR }))
    serve(STATUS_WRITE, answered({ status = "read" }))
    plugin:onNetworkConnected()
    recorder.scheduled[#recorder.scheduled].task()

    check("a book that has been closed is finished too", asked(STATUS_WRITE) == 1, asked(STATUS_WRITE))
    check("and no longer waits", waiting(plugin) == 0, waiting(plugin))

    plugin = connected({ book = syncingBook() })
    serve(LOOKUP, answered({ status = "reading", status_changed_at = os.time() - HOUR }))
    serve(STATUS_WRITE, answered({ status = "read" }))
    plugin:onEndOfBook()

    check("with a connection it goes at once", asked(STATUS_WRITE) == 1, asked(STATUS_WRITE))
    check("and nothing is kept", waiting(plugin) == 0, waiting(plugin))

    for _index, status in ipairs({ "did_not_finish", "paused", "want_to_read", "read" }) do
        plugin = finishedOffline({ book = syncingBook() })
        serve(LOOKUP, answered({ status = status, status_changed_at = os.time() + HOUR }))
        plugin:sendPendingFinishes()

        check("a later change to " .. status .. " is left alone", asked(STATUS_WRITE) == 0, asked(STATUS_WRITE))
        check("and the finish is let go after " .. status, waiting(plugin) == 0, waiting(plugin))
    end

    plugin = finishedOffline({ book = syncingBook() })
    serve(LOOKUP, answered({ status = "reading", percentage = 0.1, status_changed_at = os.time() + HOUR }))
    plugin:sendPendingFinishes()

    check("a re-read started since is not finished", asked(STATUS_WRITE) == 0, asked(STATUS_WRITE))
    check("and the finish is let go", waiting(plugin) == 0, waiting(plugin))

    plugin = finishedOffline({ book = syncingBook() })
    serve(LOOKUP, answered({ status = "reading", percentage = 0.97, status_changed_at = os.time() + HOUR }))
    serve(STATUS_WRITE, answered({ status = "read" }))
    plugin:sendPendingFinishes()

    check("a book this sync has only just moved to reading is finished", asked(STATUS_WRITE) == 1, asked(STATUS_WRITE))

    local keeps = {
        ["Seekquel cannot be reached"] = { unreachable },
        ["the file is not linked yet"] = { answers(200, { data = { book = dkjson.null } }) },
        ["syncing is off for the book"] = { answers(200, { data = { book = pausedBook() } }) },
        ["the finish itself fails"] = { answered({ status = "reading" }), answers(500, { error = "server" }) },
        ["syncing went off in between"] = { answered({ status = "reading" }), answers(200, DISCARDED) },
    }

    for reason, routes in pairs(keeps) do
        plugin = finishedOffline({ book = syncingBook() })
        serve(LOOKUP, routes[1])
        serve(STATUS_WRITE, routes[2])
        plugin:sendPendingFinishes()

        check("it keeps waiting when " .. reason, waiting(plugin) == 1, waiting(plugin))
    end

    plugin = connected({ book = syncingBook() })
    plugin.settings:toggle("finish_at_end", true)
    plugin:onEndOfBook()

    check("nothing is kept with the switch off", waiting(plugin) == 0, waiting(plugin))

    plugin = connected({ book = syncingBook() })
    for index = 1, 4 do
        plugin.settings:addPendingFinish("unlinked-" .. index, os.time())
    end
    plugin.settings:addPendingFinish(DIGEST, os.time())
    for index = 1, 4 do
        serve("GET /documents/unlinked-" .. index, answers(200, { data = { book = dkjson.null } }))
    end
    serve(LOOKUP, answered({ status = "reading" }))
    serve(STATUS_WRITE, answered({ status = "read" }))
    plugin:sendPendingFinishes()
    check("three are tried in one go", #server.calls == 3, #server.calls)
    plugin:sendPendingFinishes()
    check("books that cannot be finished do not hold back the rest", asked(STATUS_WRITE) == 1, asked(STATUS_WRITE))
    check("and they keep waiting", waiting(plugin) == 4, waiting(plugin))

    plugin = finishedOffline({ book = syncingBook() })
    serve(LOOKUP, answers(401, { error = "unauthorized" }))
    plugin:sendPendingFinishes()

    check("a refused key disconnects", plugin.settings:isConnected() == false, tostring(plugin.settings:isConnected()))
    check("but keeps the finish", waiting(plugin) == 1, waiting(plugin))

    plugin.settings:disconnect()
    check("disconnecting by hand clears it", waiting(plugin) == 0, waiting(plugin))
end

step("Any other refusal leaves the connection alone")

do
    local plugin = connected({ book = syncingBook() })

    serve(STATUS_WRITE, answers(422, { error = "invalid" }))
    plugin.api:setStatus(DIGEST, "read")

    check("the key is kept", plugin.settings:isConnected() == true, tostring(plugin.settings:isConnected()))
end

local UPDATES = "POST /documents/" .. DIGEST .. "/updates"

local function posting(destination)
    local plugin = build(true, true)

    plugin.settings:set("outbox", {})
    plugin.settings:set("post_draft", {})
    plugin.settings:set("key", "key")
    plugin.document_state.book.update = { account = "7", destination = destination, moods = { "gripped", "cozy" } }
    plugin.settings:set("post_options", { [DIGEST] = plugin.document_state.book.update })
    server.routes = {}
    server.calls = {}

    return plugin
end

local function lastDialog(kind)
    for index = #recorder.dialogs, 1, -1 do
        if recorder.dialogs[index].__kind == kind then
            return recorder.dialogs[index]
        end
    end
end

local function button(dialog, label)
    for _index, row in ipairs(dialog.buttons) do
        for _position, candidate in ipairs(row) do
            if candidate.text == label then
                return candidate
            end
        end
    end
end

step("An update carries the words, the feeling and the spoiler mark")

do
    local plugin = posting("post")

    server.routes[UPDATES] = function()
        return 200, { data = { saved_as = "post" } }
    end

    plugin:openPostScreen()
    button(lastDialog("InputDialog"), "Spoilers: no").callback()
    button(lastDialog("InputDialog"), "Add a feeling").callback()
    button(lastDialog("ButtonDialog"), "Gripped").callback()

    local dialog = lastDialog("InputDialog")
    dialog.input = "What an ending."
    button(dialog, "Post").callback()

    local sent = server.calls[#server.calls]

    check("it is sent to the book", sent.key == UPDATES, sent.key)
    check("with the words", sent.body.body == "What an ending.", sent.body.body)
    check("with the feeling", sent.body.mood == "gripped", sent.body.mood)
    check("marked as spoilers", sent.body.has_spoilers == true)
    check("sent as a post", sent.body.destination == "post", sent.body.destination)
    check("naming the account that wrote it", sent.body.account == "7", sent.body.account)
    check("nothing is left waiting", #plugin:outbox() == 0, #plugin:outbox())
    check("the reader is told", lastMessage() == "Posted to Seekquel.", lastMessage())
end

step("An update that cannot be sent waits, and goes out later")

do
    local plugin = posting("post")

    plugin:openFeelingScreen()
    button(lastDialog("ButtonDialog"), "Cozy").callback()

    check("it waits on the device", #plugin:outbox() == 1, #plugin:outbox())

    plugin.api:clearBackoff()
    server.routes[UPDATES] = function()
        return 200, { data = { saved_as = "mood" } }
    end
    plugin:sendOutbox(false)

    check("and leaves once the server answers", #plugin:outbox() == 0, #plugin:outbox())
end

step("A private book says Save, and closing keeps the draft")

do
    local plugin = posting("note")

    plugin:openPostScreen()

    local dialog = lastDialog("InputDialog")

    check("there is no Post button", button(dialog, "Post") == nil)
    check("there is a Save button", button(dialog, "Save") ~= nil)
    check("spoilers are not asked", button(dialog, "Spoilers: no") == nil)

    dialog.input = "Half a thought"
    button(dialog, "Cancel").callback()
    plugin:openPostScreen()

    check("the draft is back", lastDialog("InputDialog").input == "Half a thought", lastDialog("InputDialog").input)
    check("nothing was sent", #server.calls == 0, #server.calls)

    server.routes[UPDATES] = function()
        return 200, { data = { saved_as = "note" } }
    end
    button(lastDialog("InputDialog"), "Save").callback()

    local sent = server.calls[#server.calls]

    check("sent as a note", sent.body.destination == "note", sent.body.destination)
end

local function queued(digest, body)
    return { digest = digest, payload = { update_id = body, body = body, destination = "post" } }
end

local function answering(plugin, digest, status, answer)
    server.routes["POST /documents/" .. digest .. "/updates"] = function()
        return status, answer
    end
end

step("A paused book does not hold back the others")

do
    local plugin = posting("post")

    answering(plugin, "paused", 200, { paused = true })
    answering(plugin, DIGEST, 200, { data = { saved_as = "post" } })
    plugin.settings:set("outbox", {
        queued("paused", "one"),
        queued("paused", "two"),
        queued("paused", "three"),
        queued(DIGEST, "four"),
    })

    plugin:sendOutbox(true)

    check("the paused words keep waiting", #plugin:outbox() == 3, #plugin:outbox())
    check("a paused book is asked once", #server.calls == 2, #server.calls)
    check("the later update goes out", lastMessage() == "Posted to Seekquel.", lastMessage())
end

step("Updates the server refuses are kept as a draft")

for _index, status in ipairs({ 409, 422 }) do
    local plugin = posting("post")

    answering(plugin, DIGEST, status, { error = "refused" })
    plugin.settings:set("outbox", { queued(DIGEST, "gone " .. status) })

    plugin:sendOutbox(true)

    check("nothing waits after a " .. status, #plugin:outbox() == 0, #plugin:outbox())
    check("the words are shown after a " .. status,
        lastMessage():find("gone " .. status, 1, true) ~= nil, lastMessage())

    plugin:openPostScreen()

    local input = lastDialog("InputDialog").input

    check("the words come back as a draft after a " .. status, input == "gone " .. status, input)
end

step("An update the server does not know yet keeps waiting")

do
    local plugin = posting("post")

    answering(plugin, DIGEST, 404, { error = "not_found" })
    plugin.settings:set("outbox", { queued(DIGEST, "early") })

    plugin:sendOutbox(true)

    check("it still waits after a 404", #plugin:outbox() == 1, #plugin:outbox())
    check("the reader is told it will go later",
        lastMessage() == "Saved on this e-reader. It will be sent later.", lastMessage())
end

step("An update written under another account is dropped unseen")

do
    local plugin = posting("post")
    local messages = #recorder.messages

    answering(plugin, DIGEST, 410, { error = "gone" })
    plugin.settings:set("outbox", { queued(DIGEST, "not yours") })

    plugin:sendOutbox(true)

    check("nothing waits", #plugin:outbox() == 0, #plugin:outbox())
    check("nothing is shown", #recorder.messages == messages, #recorder.messages)

    plugin:openPostScreen()

    local input = lastDialog("InputDialog").input

    check("and nothing comes back as a draft", input == "", input)
end

step("An update that keeps failing moves behind the rest")

do
    local plugin = posting("post")

    answering(plugin, "broken", 500, { error = "server" })
    answering(plugin, DIGEST, 200, { data = { saved_as = "post" } })
    plugin.settings:set("outbox", {
        queued("broken", "one"),
        queued("broken", "two"),
        queued("broken", "three"),
        queued(DIGEST, "four"),
    })

    plugin:sendOutbox(false)
    plugin:sendOutbox(false)

    local left = plugin:outbox()

    check("only the failing ones are left", #left == 3, #left)
    for _index, entry in ipairs(left) do
        check("still the failing book", entry.digest == "broken", entry.digest)
    end
end

local function shelved(summary, receive)
    local plugin = build(true, true)
    local cache = {}

    plugin.settings:forgetBook(DIGEST)
    plugin.settings:set("receive_status", receive)
    plugin.hasBudget = function()
        return true
    end
    plugin.ui.doc_settings = {
        readSetting = function(_self, key)
            return key == "summary" and summary or nil
        end,
        saveSetting = function(_self, key, value)
            if key == "summary" then
                summary = value
            end
        end,
        flush = function() end,
    }
    plugin.ui.status = {
        markBook = function()
            summary.status = "complete"
        end,
    }
    package.loaded["ui/widget/booklist"] = {
        setBookInfoCacheProperty = function(_file, name, value)
            cache[name] = value
        end,
    }

    local writes = {}

    plugin.api.setStatus = function(_self, _digest, status)
        table.insert(writes, status)

        return { book = { status = status, status_changed_at = 900 } }
    end
    plugin.api.setRating = function(_self, _digest, rating)
        table.insert(writes, rating)

        return { book = { rating = rating } }
    end

    local function arrive(book)
        if book.changes_to_device == nil then
            book.changes_to_device = true
        end

        plugin.document_state = { book = book }
        plugin:announceSeekquelChanges(plugin:applySeekquelChanges(DIGEST, plugin.document_state))
        plugin:sendStatusChange(DIGEST)
        plugin:sendRatingChange(DIGEST)
    end

    return plugin, {
        arrive = arrive,
        writes = writes,
        cache = cache,
        summary = function()
            return summary
        end,
    }
end

step("A status set in Seekquel reaches KOReader only when the reader asked for it")

do
    local plugin, device = shelved({ status = "reading" }, false)

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100 })
    device.arrive({ status = "paused", status_changed_at = 200 })
    check("switched off, a pause stays in Seekquel", device.summary().status == "reading", device.summary().status)

    plugin.settings:set("receive_status", true)
    device.arrive({ status = "paused", status_changed_at = 200 })
    check("switched on, the same pause arrives as on hold", device.summary().status == "abandoned", device.summary().status)
    check("the file browser is told", device.cache.status == "abandoned", device.cache.status)
    check("the reader is told", lastMessage() == "Put on hold here, as it is in Seekquel.", lastMessage())

    local spoke = saidSomething()
    device.arrive({ status = "paused", status_changed_at = 200 })
    check("it is said once", not spoke(), lastMessage())

    device.arrive({ status = "reading", status_changed_at = 300 })
    check("reading again arrives", device.summary().status == "reading", device.summary().status)

    device.arrive({ status = "did_not_finish", status_changed_at = 400 })
    check("did not finish shows as on hold", device.summary().status == "abandoned", device.summary().status)

    device.arrive({ status = "want_to_read", status_changed_at = 500 })
    check("want to read changes nothing", device.summary().status == "abandoned", device.summary().status)
    check("nothing that arrived was sent back", #device.writes == 0, #device.writes)
end

step("KOReader's Abandoned is Did not finish, and On hold stays paused")

do
    local plugin, device = shelved({ status = "reading" }, true)

    package.loaded["ui/widget/booklist"].getBookStatuses = function()
        return { "reading", "abandoned", "complete", "dnf" }
    end

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100 })
    device.summary().status = "dnf"
    plugin:sendStatusChange(DIGEST)
    check("abandoning here is sent as did not finish", device.writes[1] == "did_not_finish", device.writes[1])

    plugin:sendStatusChange(DIGEST)
    check("it is sent once", #device.writes == 1, #device.writes)

    device.summary().status = "abandoned"
    plugin:sendStatusChange(DIGEST)
    check("putting it on hold afterwards is sent as paused", device.writes[2] == "paused", device.writes[2])
end

do
    local plugin, device = shelved({ status = "reading" }, true)

    package.loaded["ui/widget/booklist"].getBookStatuses = function()
        return { "reading", "abandoned", "complete", "dnf" }
    end

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100 })
    device.arrive({ status = "did_not_finish", status_changed_at = 200 })
    check("did not finish arrives as abandoned where KOReader has it", device.summary().status == "dnf", device.summary().status)
    check("the reader is told it was abandoned", lastMessage() == "Marked as abandoned here, as you did not finish it in Seekquel.", lastMessage())
    check("and nothing is sent back", #device.writes == 0, #device.writes)
end

do
    local plugin, device = shelved({ status = "dnf" }, true)

    plugin.settings:markStatus(DIGEST, "did_not_finish")
    plugin:sendStatusChange(DIGEST)
    check("an old on hold mark does not hide a new abandon", device.writes[1] == "did_not_finish", device.writes[1])
end

step("A finish still arrives with the switch off")

do
    local plugin, device = shelved({ status = "reading" }, false)

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100 })
    device.arrive({ status = "read", status_changed_at = 200 })

    check("the book is finished here", device.summary().status == "complete", device.summary().status)
    check("and is not sent back", #device.writes == 0, #device.writes)
end

step("A status changed on the device and not sent yet is kept")

do
    local plugin, device = shelved({ status = "reading" }, true)

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100 })
    device.summary().status = "complete"
    device.arrive({ status = "paused", status_changed_at = 200 })

    check("the device keeps its own", device.summary().status == "complete", device.summary().status)
    check("and sends it", device.writes[1] == "read", device.writes[1])
end

step("A rating set in Seekquel reaches KOReader without being sent back rounded")

do
    local plugin, device = shelved({ status = "reading" }, false)

    plugin:observeStatus(DIGEST)
    device.arrive({ rating = 3.5 })
    check("switched off, nothing arrives", device.summary().rating == nil, device.summary().rating)

    plugin.settings:set("receive_status", true)
    device.arrive({ rating = 3.5 })
    check("an unrated book takes the nearest whole star", device.summary().rating == 4, device.summary().rating)
    check("the file browser is told", device.cache.rating == 4, device.cache.rating)
    check("the reader is told", lastMessage() == "Rated 4 of 5 here, to match Seekquel.", lastMessage())

    local spoke = saidSomething()
    device.arrive({ rating = 4.25 })
    check("a change within the same star is silent", not spoke() and device.summary().rating == 4, lastMessage())

    device.arrive({ rating = 0.25 })
    check("the lowest rating is one star", device.summary().rating == 1, device.summary().rating)

    device.arrive({ rating = 5 })
    check("a later change arrives", device.summary().rating == 5, device.summary().rating)

    device.arrive({ rating = nil })
    check("a rating removed in Seekquel leaves this one alone", device.summary().rating == 5, device.summary().rating)
    check("nothing was sent back", #device.writes == 0, #device.writes)
end

step("A rating given on the device is never overwritten before it is sent")

do
    local plugin, device = shelved({ status = "reading", rating = 2 }, true)

    plugin:observeStatus(DIGEST)
    device.arrive({ rating = 4 })
    check("a first sight leaves both ratings alone", device.summary().rating == 2 and #device.writes == 0, device.summary().rating)

    device.arrive({ rating = 4 })
    check("and keeps leaving them alone", device.summary().rating == 2 and #device.writes == 0, device.summary().rating)

    device.arrive({ rating = 5 })
    check("a later change in Seekquel arrives", device.summary().rating == 5, device.summary().rating)

    device.summary().rating = 3
    device.arrive({ rating = 1 })
    check("an unsent change here wins", device.summary().rating == 3 and device.writes[1] == 3, device.summary().rating)

    device.summary().rating = nil
    device.arrive({ rating = 3 })
    check("a rating removed here does not come back", device.summary().rating == nil, device.summary().rating)
end

step("A rating sent before the switch was turned on can still be changed in Seekquel")

do
    local plugin, device = shelved({ status = "reading", rating = 4 }, false)

    plugin:observeStatus(DIGEST)
    plugin.settings:markRating(DIGEST, 4)
    device.arrive({ rating = 4 })
    plugin.settings:set("receive_status", true)
    device.arrive({ rating = 2 })

    check("it arrives", device.summary().rating == 2, device.summary().rating)
end

step("Nothing arrives for a book Seekquel is not syncing, or for another book")

do
    local plugin, device = shelved({ status = "reading" }, true)

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100 })
    plugin:applySeekquelChanges(DIGEST, { book = { status = "paused", status_changed_at = 200, rating = 5, changes_to_device = true, device_sync_paused = true } })
    plugin:applySeekquelChanges("another-book", { book = { status = "paused", status_changed_at = 200, rating = 5, changes_to_device = true } })
    plugin:applySeekquelChanges(DIGEST, nil)

    check("the status stays", device.summary().status == "reading", device.summary().status)
    check("and so does the rating", device.summary().rating == nil, device.summary().rating)
end

step("A highlight carries the place it was marked, and gains it once if it was sent before")

do
    local plugin = build(true, true)
    local annotation = {
        drawer = "lighten",
        text = "Ambition is not a dirty word.",
        datetime = "2026-12-20 21:14:03",
        pos0 = "/body/DocFragment[3]/body/p[12]/text().0",
        pos1 = "/body/DocFragment[3]/body/p[12]/text().29",
    }
    local payload = plugin.annotations:toPayload(annotation)

    check("the format is named", payload.pos_format == "xpointer", payload.pos_format)
    check("both ends are sent", payload.pos0 == annotation.pos0 and payload.pos1 == annotation.pos1, payload.pos0)

    local md5 = require("ffi/sha2").md5
    plugin.settings:markHighlightsSent(DIGEST, { [payload.external_id] = md5(annotation.text .. "|") })

    local pending, fingerprints = plugin:unsentHighlights(DIGEST, { payload })
    check("one sent without a place goes again", #pending == 1, #pending)

    plugin.settings:markHighlightsSent(DIGEST, fingerprints)
    check("and only once", #plugin:unsentHighlights(DIGEST, { payload }) == 0)

    local pdf = plugin.annotations:toPayload({
        drawer = "lighten",
        text = "A line in a PDF.",
        datetime = "2026-12-20 21:14:03",
        pos0 = { page = 4, x = 10.5, y = 20, zoom = 1 },
        pos1 = { page = 4, x = 90, y = 20, zoom = 1 },
    })
    check("a PDF place is its page and point", pdf.pos_format == "pdf" and pdf.pos0 == "4,10.5,20" and pdf.pos1 == "4,90,20", pdf.pos0)

    local bare = plugin.annotations:toPayload({ drawer = "lighten", text = "No place.", pageno = 3 })
    check("a highlight with no place still goes", bare.text == "No place." and bare.pos_format == nil and bare.pos0 == nil, bare.pos_format)
end

step("A KOnnotation name travels with its highlight, and a bare color name does not")

do
    local plugin = build(true, true)
    local function marked(label, drawer)
        return plugin.annotations:toPayload({
            drawer = "underscore",
            color = "olive",
            text = "I would always rather be happy than dignified.",
            datetime = "2026-12-25 10:00:00",
            pageno = 3,
            kn_label = { category = "Felt", label = label, drawer = drawer or "underscore", color = "olive" },
        })
    end

    check("nothing is sent without KOnnotation", marked("Broke me").highlighter == nil)
    check("olive stays olive without KOnnotation", marked("Broke me").color == "olive", marked("Broke me").color)

    package.loaded["konnotation/palette"] = { byId = function(id) return id == "olive" and { key = "pink" } or nil end }
    package.loaded["konnotation/themes"] = { colorName = function(key) return key == "pink" and "Rose" or key end }

    local named = marked("Broke me")
    check("the name and style are sent", named.highlighter.name == "Broke me" and named.highlighter.style == "underscore", named.highlighter)
    check("a color's own name is not a highlighter", marked("Rose").highlighter == nil)
    check("KOnnotation's pink is sent as pink", named.color == "red", named.color)
    check("a name from before a restyle is not sent", marked("Broke me", "lighten").highlighter == nil)

    local bare = marked("Rose")
    check("naming a highlight sends it once more", plugin.annotations:fingerprint(named) ~= plugin.annotations:fingerprint(bare))

    package.loaded["konnotation/palette"] = nil
    package.loaded["konnotation/themes"] = nil
end

step("Outside the beta nothing but a finish arrives, whatever the switch says")

do
    for _index, permitted in ipairs({ "closed", "older server" }) do
        local plugin, device = shelved({ status = "reading" }, true)
        local allowed = nil

        if permitted == "closed" then
            allowed = false
        end

        local function without(book)
            book.changes_to_device = allowed
            plugin.document_state = { book = book }
            plugin:announceSeekquelChanges(plugin:applySeekquelChanges(DIGEST, plugin.document_state))
        end

        plugin:observeStatus(DIGEST)
        without({ status = "reading", status_changed_at = 100 })
        without({ status = "paused", status_changed_at = 200, rating = 5 })
        check(permitted .. ": the status and rating stay",
            device.summary().status == "reading" and device.summary().rating == nil, device.summary().status)

        without({ status = "read", status_changed_at = 300 })
        check(permitted .. ": a finish still arrives", device.summary().status == "complete", device.summary().status)
    end
end

step("The switch is offered on the device only while Seekquel offers it")

do
    local plugin = build(true, true)

    local function offered()
        for _index, item in ipairs(plugin:settingsItems()) do
            if item.text == "Update status and rating from Seekquel" then
                return true
            end
        end

        return false
    end

    plugin.settings:set("changes_offered", nil)
    check("not before the server has said so", not offered())

    plugin:adoptDocument(DIGEST, { book = { changes_to_device = true } })
    check("there once it has", offered())

    plugin:adoptDocument(DIGEST, { match_status = "pending" })
    check("a file with no book says nothing about it", offered())

    plugin:adoptDocument(DIGEST, { book = {} })
    check("gone when it stops", not offered())
end

step("A book whose status was never dated still takes its first change")

do
    local plugin, device = shelved({ status = "reading" }, true)

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading" })
    device.arrive({ status = "paused", status_changed_at = 100 })

    check("the first dated change arrives", device.summary().status == "abandoned", device.summary().status)
end

step("An old finish never flips a book on first sight")

do
    local plugin, device = shelved({ status = "reading" }, true)

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "read", status_changed_at = 100 })
    device.arrive({ status = "read", status_changed_at = 100 })

    check("the re-read stays on reading", device.summary().status == "reading", device.summary().status)
    check("and nothing is sent", #device.writes == 0, #device.writes)
end

step("With sending off, a change made here does not block Seekquel for good")

do
    local plugin, device = shelved({ status = "reading", rating = 2 }, true)

    plugin.settings:set("send_status", false)
    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100, rating = 2 })
    device.summary().status = "complete"
    device.summary().rating = 5
    device.arrive({ status = "reading", status_changed_at = 100, rating = 2 })
    check("the change here stands until Seekquel changes",
        device.summary().status == "complete" and device.summary().rating == 5, device.summary().status)

    device.arrive({ status = "paused", status_changed_at = 200, rating = 3 })
    check("then the newer status arrives", device.summary().status == "abandoned", device.summary().status)
    check("and the newer rating", device.summary().rating == 3, device.summary().rating)
    check("and nothing is sent", #device.writes == 0, #device.writes)

    plugin.settings:set("send_status", true)
end

step("An On hold recorded before 1.16 is not mistaken for an unsent change")

do
    local plugin, device = shelved({ status = "abandoned" }, true)

    plugin.settings:markStatus(DIGEST, "did_not_finish")
    plugin.settings:setStatusMark(DIGEST, 100)
    device.arrive({ status = "reading", status_changed_at = 200 })

    check("reading arrives", device.summary().status == "reading", device.summary().status)
    check("and is not sent back", #device.writes == 0, #device.writes)
end

step("Both sides reaching the same answer is silent")

do
    local plugin, device = shelved({ status = "reading" }, true)

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100 })

    local spoke = saidSomething()
    device.arrive({ status = "reading", status_changed_at = 200 })
    device.arrive({ status = "paused", status_changed_at = 300 })
    device.arrive({ status = "did_not_finish", status_changed_at = 400 })
    device.arrive({ status = "reading", status_changed_at = 350 })

    check("an older answer arriving late changes nothing", device.summary().status == "abandoned", device.summary().status)
    check("only the one real change was announced", spoke() and lastMessage() == "Put on hold here, as it is in Seekquel.",
        lastMessage())
end

step("Values that are not a rating are ignored")

do
    local plugin, device = shelved({ status = "reading" }, true)

    plugin:observeStatus(DIGEST)

    for _index, value in ipairs({ 0, "0.00", -1, "", "five", false, {}, function() end }) do
        device.arrive({ rating = value })
    end

    check("none of them reaches the book", device.summary().rating == nil, tostring(device.summary().rating))

    device.arrive({ rating = "3.50" })
    check("a rating sent as text does", device.summary().rating == 4, tostring(device.summary().rating))
end

step("Every step of every rating scale lands on a whole star")

do
    local plugin = build(true, true)
    local wrong = nil

    for step_index = 1, 50 do
        local rating = step_index / 10
        local stars = plugin:nearestStars(rating)

        if stars < 1 or stars > 5 or stars ~= math.floor(stars) or (rating >= 1 and math.abs(stars - rating) > 0.5001) then
            wrong = rating
        end
    end

    check("from a tenth to five", wrong == nil, wrong)
end

step("A book whose details cannot be written is left alone and tried again")

do
    local plugin, device = shelved({ status = "reading" }, true)

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100 })

    local working = plugin.ui.doc_settings.saveSetting
    local flush = plugin.ui.doc_settings.flush
    plugin.ui.doc_settings.readSetting = function()
        return { status = "reading" }
    end
    plugin.ui.doc_settings.saveSetting = function()
        error("read-only")
    end

    local spoke = saidSomething()
    local ok = pcall(device.arrive, { status = "paused", status_changed_at = 200, rating = 4 })
    check("a failed write is not an error on screen", ok and not spoke(), lastMessage())
    check("and is not counted as done", plugin.settings:statusMark(DIGEST) == 100 and plugin.settings:heldRating(DIGEST) == nil,
        plugin.settings:statusMark(DIGEST))

    plugin.ui.doc_settings.saveSetting = working
    plugin.ui.doc_settings.flush = flush
    plugin.ui.doc_settings = nil
    check("a book with no settings is no error", pcall(plugin.applySeekquelChanges, plugin, DIGEST,
        { book = { status = "paused", status_changed_at = 300, rating = 4, changes_to_device = true } }))
end

step("KOReader without a book list to refresh still takes the change")

do
    local plugin, device = shelved({ status = "reading" }, true)

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100 })
    package.loaded["ui/widget/booklist"] = nil
    device.arrive({ status = "paused", status_changed_at = 200, rating = 4 })

    check("both arrive", device.summary().status == "abandoned" and device.summary().rating == 4, device.summary().status)
end

step("A status or rating chosen in the Seekquel menu shows in KOReader too")

do
    local plugin, device = shelved({ status = "reading" }, true)
    local answer = { status = "paused", status_changed_at = 500, rating = "2.50", changes_to_device = true }

    plugin.whenOnline = function(_self, task)
        task()
    end
    plugin.api.setStatus = function(_self, _digest, status)
        table.insert(device.writes, status)

        return { book = answer }
    end
    plugin.api.setRating = plugin.api.setStatus

    plugin:observeStatus(DIGEST)
    plugin:setStatus("paused", "Paused")
    check("the status shows", device.summary().status == "abandoned", device.summary().status)

    plugin:setRating(3, "Rated.")
    check("the rating shows as Seekquel kept it, rounded", device.summary().rating == 3, device.summary().rating)

    plugin:sendStatusChange(DIGEST)
    plugin:sendRatingChange(DIGEST)
    check("each was sent once", #device.writes == 2, #device.writes)

    answer = { status = "reading", status_changed_at = 600, changes_to_device = true }
    plugin:setRating(nil, "Removed.")
    check("removing it in the menu leaves KOReader's star", device.summary().rating == 3, device.summary().rating)

    plugin.settings:set("receive_status", false)
    plugin:setStatus("reading", "Reading")
    check("with the switch off the menu leaves KOReader alone", device.summary().status == "abandoned", device.summary().status)
end

step("Linking the file to another book starts over")

do
    local plugin, device = shelved({ status = "reading" }, true)

    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100, rating = 4 })
    plugin.settings:forgetBook(DIGEST)
    plugin:observeStatus(DIGEST)
    device.arrive({ status = "read", status_changed_at = 900, rating = 1 })

    check("the other book's finish and rating do not overwrite this one",
        device.summary().status == "reading" and device.summary().rating == 4, device.summary().status)
end

step("A change made right after linking is not taken for the first sight")

do
    local plugin, device = shelved({ status = "reading" }, true)
    local flushed = 0

    plugin.whenOnline = function(_self, task)
        task()
    end
    plugin.pushNow = function() end
    plugin.api.linkDocument = function()
        return { book = { status = "reading", status_changed_at = 100, changes_to_device = true } }
    end
    plugin:link("some-work", "Linked.")
    device.arrive({ status = "paused", status_changed_at = 200 })
    check("it arrives on the first sync", device.summary().status == "abandoned", device.summary().status)

    plugin.settings:forgetBook(DIGEST)
    plugin:observeStatus(DIGEST)
    plugin:adoptDocument(DIGEST, { book = { status = "paused", status_changed_at = 200, changes_to_device = true } })
    plugin.ui.doc_settings.flush = function()
        flushed = flushed + 1
    end
    device.arrive({ status = "read", status_changed_at = 300 })
    check("a book Seekquel matched by itself is the same", device.summary().status == "complete", device.summary().status)
    check("a finish is saved at once, not when the book closes", flushed == 1, flushed)
end

step("Sync now says what changed in the same message as its result")

do
    local plugin, device = shelved({ status = "reading" }, true)

    plugin.whenOnline = function(_self, task)
        task()
    end
    plugin:observeStatus(DIGEST)
    device.arrive({ status = "reading", status_changed_at = 100 })

    local answer = { match_status = "matched", book = { status = "paused", status_changed_at = 200, changes_to_device = true } }
    plugin.pushNow = function(_self, _asked, _leaving, _continuing, _prepared, completed)
        plugin.document_state = answer
        completed(true, true, plugin:applySeekquelChanges(DIGEST, answer))
    end

    for _index, summary in ipairs({ false, true }) do
        plugin.settings:set("show_reading_summary", summary)
        plugin.manual_sync_at = nil
        plugin:syncNow()

        check("the change is in it, summary " .. tostring(summary),
            (lastMessage() or ""):find("Put on hold here, as it is in Seekquel.", 1, true) ~= nil, lastMessage())

        plugin.settings:setStatusMark(DIGEST, 100)
        device.summary().status = "reading"
        plugin.settings:markStatus(DIGEST, "reading")
    end

    plugin.settings:set("show_reading_summary", nil)
end

harness.report()
