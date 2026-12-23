local ButtonDialog = require("ui/widget/buttondialog")
local Device = require("device")
local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local _ = require("gettext")
local T = require("ffi/util").template

local Post = {}

local MOODS = {
    { key = "curious", label = _("Curious") },
    { key = "absorbed", label = _("Absorbed") },
    { key = "wonder", label = _("Wonder") },
    { key = "gripped", label = _("Gripped") },
    { key = "dread", label = _("Dread") },
    { key = "exhilarated", label = _("Exhilarated") },
    { key = "amused", label = _("Amused") },
    { key = "melancholy", label = _("Melancholy") },
    { key = "nostalgic", label = _("Nostalgic") },
    { key = "moved", label = _("Moved") },
    { key = "connected", label = _("Connected") },
    { key = "cozy", label = _("Cozy") },
    { key = "frustrated", label = _("Frustrated") },
    { key = "underwhelmed", label = _("Underwhelmed") },
    { key = "confused", label = _("Confused") },
}

local MOODS_PER_ROW = 3
local MAX_BODY_CHARACTERS = 2000
local BODY_BOX_HEIGHT = 80
local MAX_SENDS_PER_RUN = 3
local REFUSED_STATUSES = { [409] = true, [422] = true }
local DISCARDED_STATUS = 410
local STOPPING_STATUSES = { [401] = true, [429] = true }

local SAVED_AS_TEXT = {
    post = _("Posted to Seekquel."),
    note = _("Saved to your private notes in Seekquel."),
    mood = _("Feeling saved."),
}
local QUEUED_TEXT = _("Saved on this e-reader. It will be sent when you are back online.")
local LATER_TEXT = _("Saved on this e-reader. It will be sent later.")
local TOO_LONG_TEXT = _("That is too long. Keep it under 2000 characters.")
local REFUSED_TEXT = _("Seekquel could not accept an update, so it is kept as a draft in that book:\n\n%1")
local EMPTY_TEXT = _("Write something or pick a feeling first.")
local NEVER_LOOKED_UP_TEXT = _("Connect to the internet once with this book open, then try again.")
local FEELINGS_OFF_TEXT = _("Feelings are not available on your account yet.")

local function moodLabel(key)
    for _index, mood in ipairs(MOODS) do
        if mood.key == key then
            return mood.label
        end
    end

    return nil
end

local function characters(text)
    return select(2, text:gsub("[^\128-\191]", ""))
end

local function trimmed(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function merged(older, newer)
    local first, second = trimmed(older.body), trimmed(newer.body)

    return {
        body = (first ~= "" and second ~= "") and first .. "\n\n" .. second or first .. second,
        mood = newer.mood or older.mood,
        has_spoilers = older.has_spoilers == true or newer.has_spoilers == true,
    }
end

function Post:rememberPostOptions(digest, state)
    local book = type(state.book) == "table" and state.book or nil
    local stored = self.settings:get("post_options", {})

    stored[digest] = book ~= nil and type(book.update) == "table" and book.update or nil
    self.settings:set("post_options", stored)
end

function Post:postOptions()
    if self.digest == nil then
        return nil
    end

    return self.settings:get("post_options", {})[self.digest]
end

function Post:postObstacle()
    local obstacle = self:bookObstacle()

    if obstacle ~= nil then
        return obstacle
    end

    if self:isPaused() then
        return _("Syncing is off for this book, so nothing would be kept.")
    end

    if self:isLinked() then
        return nil
    end

    if self.document_state ~= nil then
        return self:linkObstacle()
    end

    if self:postOptions() == nil then
        return NEVER_LOOKED_UP_TEXT
    end

    return nil
end

function Post:draft()
    return self.settings:get("post_draft", {})[self.digest] or {}
end

function Post:saveDraft(draft)
    local drafts = self.settings:get("post_draft", {})
    local empty = draft ~= nil and trimmed(draft.body) == "" and draft.mood == nil and not draft.has_spoilers

    drafts[self.digest] = not empty and draft or nil
    self.settings:set("post_draft", drafts)
end

function Post:keepRefused(entry)
    local refused = self.settings:get("post_refused", {})

    refused[entry.digest] = merged(refused[entry.digest] or {}, entry.payload)
    self.settings:set("post_refused", refused)
end

function Post:restoreRefused()
    local refused = self.settings:get("post_refused", {})
    local kept = refused[self.digest]

    if kept == nil then
        return self:draft()
    end

    local draft = merged(kept, self:draft())

    refused[self.digest] = nil
    self.settings:set("post_refused", refused)
    self:saveDraft(draft)

    return draft
end

function Post:currentPlace()
    local percentage = select(2, self.position:reportable())

    if percentage == nil then
        percentage = select(2, self:currentPosition())
    end

    local ok, title = pcall(function()
        return self.ui.toc:getTocTitleOfCurrentPage()
    end)

    title = ok and type(title) == "string" and trimmed(title) or ""

    return percentage, title ~= "" and title or nil
end

function Post:placeLine()
    local percentage, chapter = self:currentPlace()
    local parts = {}
    local book = self:book()
    local props = self.ui.doc_props or {}
    local title = (book and book.title) or props.display_title or props.title

    if title then
        table.insert(parts, title)
    end

    if chapter then
        table.insert(parts, chapter)
    end

    if percentage then
        table.insert(parts, T(_("%1% in"), math.floor(percentage * 100 + 0.5)))
    end

    return table.concat(parts, " · ")
end

function Post:moodChoices()
    local options = self:postOptions()

    if options == nil or type(options.moods) ~= "table" then
        local all = {}

        for _index, mood in ipairs(MOODS) do
            table.insert(all, mood.key)
        end

        return all
    end

    local known = {}

    for _index, key in ipairs(options.moods) do
        if moodLabel(key) then
            table.insert(known, key)
        end
    end

    return known
end

function Post:showMoods(selected, chosen)
    local dialog
    local buttons, row = {}, {}

    for _index, key in ipairs(self:moodChoices()) do
        table.insert(row, {
            text = key == selected and T(_("[ %1 ]"), moodLabel(key)) or moodLabel(key),
            callback = function()
                UIManager:close(dialog)
                chosen(key)
            end,
        })

        if #row == MOODS_PER_ROW then
            table.insert(buttons, row)
            row = {}
        end
    end

    if #row > 0 then
        table.insert(buttons, row)
    end

    table.insert(buttons, { {
        text = selected and _("No feeling") or _("Cancel"),
        callback = function()
            UIManager:close(dialog)
            chosen(nil)
        end,
    } })

    dialog = ButtonDialog:new({
        title = _("How did it feel?"),
        title_align = "center",
        buttons = buttons,
    })

    UIManager:show(dialog)
end

function Post:openPostScreen()
    if self:blockedBy(self:postObstacle()) then
        return
    end

    local draft = self:restoreRefused()
    local options = self:postOptions() or {}
    local private = options.destination == "note"
    local dialog

    local keep = function()
        draft.body = dialog:getInputText()
        self:saveDraft(draft)
        UIManager:close(dialog)
    end

    local choices = {}

    if #self:moodChoices() > 0 then
        table.insert(choices, {
            text = draft.mood and T(_("Feeling: %1"), moodLabel(draft.mood)) or _("Add a feeling"),
            callback = function()
                keep()
                self:showMoods(draft.mood, function(mood)
                    draft.mood = mood
                    self:saveDraft(draft)
                    self:openPostScreen()
                end)
            end,
        })
    end

    if not private then
        table.insert(choices, {
            text = draft.has_spoilers and _("Spoilers: yes") or _("Spoilers: no"),
            callback = function()
                keep()
                draft.has_spoilers = not draft.has_spoilers
                self:saveDraft(draft)
                self:openPostScreen()
            end,
        })
    end

    local send = {
        {
            text = _("Cancel"),
            id = "close",
            callback = keep,
        },
        {
            text = private and _("Save") or _("Post"),
            callback = function()
                local body = trimmed(dialog:getInputText())

                if body == "" and draft.mood == nil then
                    self:notify(EMPTY_TEXT)

                    return
                end

                if characters(body) > MAX_BODY_CHARACTERS then
                    self:notify(TOO_LONG_TEXT)

                    return
                end

                UIManager:close(dialog)
                self:saveDraft(nil)
                self:submitUpdate(body ~= "" and body or nil, draft.mood, draft.has_spoilers == true,
                    private and "note" or "post")
            end,
        },
    }

    local buttons = {}

    if #choices > 0 then
        table.insert(buttons, choices)
    end

    table.insert(buttons, send)

    dialog = InputDialog:new({
        title = private and _("Save a private note") or _("Post an update"),
        description = self:placeLine(),
        input = draft.body or "",
        input_hint = _("What did you think?"),
        allow_newline = true,
        text_height = Device.screen and Device.screen:scaleBySize(BODY_BOX_HEIGHT) or nil,
        buttons = buttons,
    })

    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function Post:openFeelingScreen()
    if self:blockedBy(self:postObstacle()) then
        return
    end

    if #self:moodChoices() == 0 then
        self:notify(FEELINGS_OFF_TEXT)

        return
    end

    self:showMoods(nil, function(mood)
        if mood ~= nil then
            self:submitUpdate(nil, mood, false)
        end
    end)
end

function Post:outbox()
    return self.settings:get("outbox", {})
end

function Post:submitUpdate(body, mood, has_spoilers, destination)
    local percentage, chapter = self:currentPlace()
    local options = self:postOptions() or {}
    local sequence = self.settings:get("update_sequence", 0) + 1
    local outbox = self:outbox()

    self.settings:set("update_sequence", sequence)

    table.insert(outbox, {
        digest = self.digest,
        payload = {
            update_id = table.concat({ self.digest:sub(1, 8), os.time(), sequence }, "-"),
            date = os.date("%Y-%m-%d"),
            body = body,
            mood = mood,
            has_spoilers = has_spoilers,
            destination = destination,
            account = options.account,
            percentage = percentage,
            chapter_title = chapter,
        },
    })

    self.settings:set("outbox", outbox)

    if not self:canReachNetwork() then
        self:notify(QUEUED_TEXT)

        return
    end

    self.api:clearBackoff()
    self:whenOnline(function()
        self:sendProgress()
        self:sendOutbox(true)
    end)
end

function Post:sendOutbox(asked)
    local outbox = self:outbox()
    local waiting, failing, held = {}, {}, {}
    local attempts = 0
    local reachable = true
    local offline = false
    local saved_as, latest_dropped

    for index, entry in ipairs(outbox) do
        if reachable and attempts < MAX_SENDS_PER_RUN and not held[entry.digest] then
            local result, status = self.api:postUpdate(entry.digest, entry.payload)

            if result ~= nil and result.paused == true then
                held[entry.digest] = true
                table.insert(waiting, entry)
            elseif result ~= nil and type(result.data) == "table" and result.data.saved_as then
                attempts = attempts + 1

                if index == #outbox then
                    saved_as = result.data.saved_as
                end
            elseif REFUSED_STATUSES[status] then
                attempts = attempts + 1
                latest_dropped = index == #outbox
                self:keepRefused(entry)
                self:notify(T(REFUSED_TEXT, entry.payload.body or moodLabel(entry.payload.mood) or ""))
            elseif status == DISCARDED_STATUS then
                attempts = attempts + 1
                latest_dropped = index == #outbox
            elseif status == nil or STOPPING_STATUSES[status] then
                reachable = false
                offline = status == nil
                table.insert(waiting, entry)
            else
                attempts = attempts + 1
                table.insert(failing, entry)
            end
        else
            table.insert(waiting, entry)
        end
    end

    for _index, entry in ipairs(failing) do
        table.insert(waiting, entry)
    end

    self.settings:set("outbox", waiting)

    if asked and not latest_dropped then
        self:notify(saved_as and SAVED_AS_TEXT[saved_as] or offline and QUEUED_TEXT or LATER_TEXT)
    end
end

function Post:scheduleOutbox()
    if self.outbox_scheduled or (#self:outbox() == 0 and #self.settings:pendingFinishes() == 0) then
        return
    end

    self.outbox_scheduled = true

    self:scheduleTask(self.OUTBOX_DELAY_SECONDS, function()
        self.outbox_scheduled = false
        self:whenOnline(function()
            self:sendPendingFinishes()
            self:sendOutbox(false)
        end)
    end)
end

Post.OUTBOX_DELAY_SECONDS = 8

function Post.attach(plugin)
    for name, value in pairs(Post) do
        if name ~= "attach" then
            plugin[name] = value
        end
    end
end

return Post
