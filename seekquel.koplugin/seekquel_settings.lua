local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")

local Settings = {}
Settings.__index = Settings

local FILENAME = "seekquel.lua"

local DEFAULT_SYNC_URL = "https://api.seekquel.app/koreader"
local DEFAULT_PAGES_BEFORE_PUSH = 20
local DEFAULT_SYNC_INTERVAL_MINUTES = 15
local SECONDS_PER_DAY = 86400
local LEGACY_HISTORY_DAYS = 7
local DEVICE_REPORT_INTERVAL_SECONDS = 3600

local PER_BOOK_KEYS = {
    "history_synced",
    "history_fingerprint",
    "history_invalid",
    "upload_deferred",
    "details_sent",
    "highlights_sent",
    "status_seen",
    "status_mark",
    "rating_seen",
    "rating_held",
    "reading_summaries",
    "resume_dismissed",
    "sync_paused",
    "post_options",
}

Settings.UPLOAD_HIGHLIGHTS = "highlights"
Settings.UPLOAD_READING_TIME = "reading_time"

function Settings:new()
    local instance = setmetatable({}, self)
    instance.store = LuaSettings:open(DataStorage:getSettingsDir() .. "/" .. FILENAME)

    return instance
end

function Settings:get(key, fallback)
    local value = self.store:readSetting(key)

    if value == nil then
        return fallback
    end

    return value
end

function Settings:set(key, value)
    self.store:saveSetting(key, value)
    self.store:flush()
end

function Settings:syncUrl()
    return self:get("sync_url", DEFAULT_SYNC_URL)
end

function Settings:setSyncUrl(value)
    self:set("sync_url", value)
end

function Settings:key()
    return self:get("key")
end

function Settings:setKey(value)
    self:set("key", value)
end

function Settings:isConnected()
    local key = self:key()

    return key ~= nil and key ~= ""
end

function Settings:disconnect()
    self:set("key", nil)
    self:set("device_id", nil)
    self:set("applied_settings_revision", nil)
    self:set("timezone_offset", nil)
    self:set("latest_version", nil)
    self:set("pending_restart", nil)
    self:set("unreachable_until", nil)
    self:set("slowest_call", nil)
    self:set("reading_time_state", nil)
    self:set("reading_time_recorded", nil)
    self:set("statistics_digest", nil)
    self:set("statistics_plugin", nil)
    self:set("last_device_report_at", nil)
    self:set("reading_snapshot", nil)
    self:set("changes_offered", nil)
    self:set("highlights_offered", nil)
    self:set("update_offered", nil)
    self:set("update_attempt", nil)
    self:set("post_draft", nil)
    self:set("post_refused", nil)
    self:set("outbox", nil)
    self:set("pending_finishes", nil)

    for _index, key in ipairs(PER_BOOK_KEYS) do
        self:set(key, nil)
    end
end

function Settings:isEnabled(key, fallback)
    return self:get(key, fallback) == true
end

function Settings:toggle(key, fallback)
    local next_value = not self:isEnabled(key, fallback)
    self:set(key, next_value)

    return next_value
end

function Settings:pagesBeforePush()
    return self:get("pages_before_push", DEFAULT_PAGES_BEFORE_PUSH)
end

function Settings:syncIntervalMinutes()
    return tonumber(self:get("sync_interval_minutes", DEFAULT_SYNC_INTERVAL_MINUTES)) or DEFAULT_SYNC_INTERVAL_MINUTES
end

function Settings:setSyncIntervalMinutes(minutes)
    self:set("sync_interval_minutes", minutes)
end

function Settings:markBusy(label)
    self:set("busy", { label = label, at = os.time() })
end

function Settings:clearBusy()
    self:set("busy", nil)
end

function Settings:markUnreachable(seconds)
    self:set("unreachable_until", os.time() + seconds)
end

function Settings:clearUnreachable()
    if self:get("unreachable_until") == nil then
        return
    end

    self:set("unreachable_until", nil)
end

function Settings:isUnreachable()
    local deadline = tonumber(self:get("unreachable_until"))

    return deadline ~= nil and os.time() < deadline
end

function Settings:takeInterruption()
    local busy = self:get("busy")

    if busy == nil then
        return nil
    end

    self:set("busy", nil)
    self:set("last_interruption", busy)

    return busy
end

function Settings:lastInterruption()
    return self:get("last_interruption")
end

function Settings:clearInterruption()
    self:set("last_interruption", nil)
end

function Settings:recordTiming(label, seconds)
    local slowest = self:get("slowest_call")

    if slowest ~= nil and slowest.seconds >= seconds then
        return
    end

    self:set("slowest_call", { label = label, seconds = seconds, at = os.time() })
end

function Settings:slowestCall()
    return self:get("slowest_call")
end

function Settings:clearTiming(reported)
    if reported == nil then
        return
    end

    local slowest = self:get("slowest_call")

    if slowest == nil then
        return
    end

    if slowest.at ~= reported.at or slowest.seconds ~= reported.seconds or slowest.label ~= reported.label then
        return
    end

    self:set("slowest_call", nil)
end

function Settings:lastSync()
    return self:get("last_sync_at"), self:get("last_sync_ok")
end

function Settings:recordSync(ok)
    self:set("last_sync_at", os.time())
    self:set("last_sync_ok", ok == true)
end

function Settings:readingTime()
    return self:get("reading_time_state"), self:get("reading_time_recorded")
end

function Settings:recordReadingTime(state, recorded)
    if self:get("reading_time_state") == state and self:get("reading_time_recorded") == recorded then
        return
    end

    self:set("reading_time_state", state)
    self:set("reading_time_recorded", recorded)
end

function Settings:statistics()
    return self:get("statistics_digest"), self:get("statistics_plugin")
end

function Settings:recordStatistics(digest, plugin)
    if self:get("statistics_digest") == digest and self:get("statistics_plugin") == plugin then
        return
    end

    self:set("statistics_digest", digest)
    self:set("statistics_plugin", plugin)
end

function Settings:lastDeviceReport()
    return tonumber(self:get("last_device_report_at"))
end

function Settings:isDeviceReportDue()
    local last = self:lastDeviceReport()

    return last == nil or os.time() - last >= DEVICE_REPORT_INTERVAL_SECONDS
end

function Settings:markDeviceReported()
    self:set("last_device_report_at", os.time())
end

function Settings:readingSnapshot()
    return self:get("reading_snapshot")
end

function Settings:setReadingSnapshot(snapshot)
    self:set("reading_snapshot", snapshot)
end

function Settings:readingSummary(digest)
    local summaries = self:get("reading_summaries", {})

    return summaries[digest]
end

function Settings:recordReadingSummary(digest, summary)
    local summaries = self:get("reading_summaries", {})
    summaries[digest] = summary
    self:set("reading_summaries", summaries)
end

function Settings:dismissedResume(digest)
    local dismissed = self:get("resume_dismissed", {})

    return tonumber(dismissed[digest])
end

function Settings:setDismissedResume(digest, percentage)
    local dismissed = self:get("resume_dismissed", {})
    dismissed[digest] = percentage
    self:set("resume_dismissed", dismissed)
end

function Settings:appliedSettingsRevision()
    return tonumber(self:get("applied_settings_revision", 0)) or 0
end

function Settings:markSettingsApplied(revision)
    self:set("applied_settings_revision", revision)
end

function Settings:latestVersion()
    return self:get("latest_version")
end

function Settings:setLatestVersion(value)
    self:set("latest_version", value)
end

function Settings:pendingRestart()
    return self:get("pending_restart")
end

function Settings:setPendingRestart(from, to)
    self:set("pending_restart", from and { from = from, to = to } or nil)
end

function Settings:updateOffered()
    return self:get("update_offered")
end

function Settings:markUpdateOffered(version)
    self:set("update_offered", version)
end

function Settings:updateAttempt()
    return self:get("update_attempt")
end

function Settings:recordUpdateAttempt(from, to, outcome)
    self:set("update_attempt", { from = from, to = to, outcome = outcome, at = os.time() })
end

function Settings:timezoneOffset()
    return tonumber(self:get("timezone_offset"))
end

function Settings:setTimezoneOffset(minutes)
    self:set("timezone_offset", minutes)
end

function Settings:historySyncedAt(digest)
    local synced = self:get("history_synced", {})
    local stamp = synced[digest]

    if stamp == true then
        return os.time() - (LEGACY_HISTORY_DAYS * SECONDS_PER_DAY)
    end

    return tonumber(stamp)
end

function Settings:markHistorySynced(digest, fingerprint)
    local synced = self:get("history_synced", {})
    synced[digest] = os.time()
    self:set("history_synced", synced)

    if fingerprint ~= nil then
        local prints = self:get("history_fingerprint", {})
        prints[digest] = fingerprint
        self:set("history_fingerprint", prints)
    end
end

function Settings:historyFingerprint(digest)
    local prints = self:get("history_fingerprint", {})

    return prints[digest]
end

function Settings:refusedHistory(digest)
    local refused = self:get("history_invalid", {})

    return refused[digest]
end

function Settings:markHistoryRefused(digest, fingerprint)
    local refused = self:get("history_invalid", {})
    refused[digest] = fingerprint
    self:set("history_invalid", refused)
end

function Settings:deferredUpload(digest)
    local deferred = self:get("upload_deferred", {})

    return deferred[digest]
end

function Settings:readingTimeFirst(digest)
    return self:deferredUpload(digest) == Settings.UPLOAD_READING_TIME
end

function Settings:markUploadDeferred(digest, kind)
    local deferred = self:get("upload_deferred", {})

    if deferred[digest] == kind then
        return
    end

    deferred[digest] = kind
    self:set("upload_deferred", deferred)
end

function Settings:clearUploadDeferred(digest)
    local deferred = self:get("upload_deferred", {})

    if deferred[digest] == nil then
        return
    end

    deferred[digest] = nil
    self:set("upload_deferred", deferred)
end

function Settings:forgetBook(digest)
    for _index, key in ipairs(PER_BOOK_KEYS) do
        local stored = self:get(key, {})

        if stored[digest] ~= nil then
            stored[digest] = nil
            self:set(key, stored)
        end
    end
end

function Settings:isSyncPaused(digest)
    local paused = self:get("sync_paused", {})

    return paused[digest] == true
end

function Settings:markSyncPaused(digest, paused)
    local stored = self:get("sync_paused", {})
    local value = nil

    if paused then
        value = true
    end

    if stored[digest] == value then
        return
    end

    stored[digest] = value
    self:set("sync_paused", stored)
end

function Settings:lastStatus(digest)
    local seen = self:get("status_seen", {})

    return seen[digest]
end

function Settings:markStatus(digest, status)
    local seen = self:get("status_seen", {})
    seen[digest] = status
    self:set("status_seen", seen)
end

function Settings:lastRating(digest)
    local seen = self:get("rating_seen", {})

    return seen[digest]
end

function Settings:markRating(digest, rating)
    local seen = self:get("rating_seen", {})
    seen[digest] = rating
    self:set("rating_seen", seen)
end

function Settings:heldRating(digest)
    local held = self:get("rating_held", {})

    return held[digest]
end

function Settings:markHeldRating(digest, rating)
    local held = self:get("rating_held", {})
    held[digest] = rating
    self:set("rating_held", held)
end

function Settings:statusMark(digest)
    local marks = self:get("status_mark", {})

    return tonumber(marks[digest])
end

function Settings:setStatusMark(digest, changed_at)
    local marks = self:get("status_mark", {})
    marks[digest] = changed_at
    self:set("status_mark", marks)
end

function Settings:pendingFinishes()
    return self:get("pending_finishes", {})
end

function Settings:setPendingFinishes(finishes)
    self:set("pending_finishes", finishes)
end

function Settings:addPendingFinish(digest, finished_at)
    local finishes = {}

    for _index, finish in ipairs(self:pendingFinishes()) do
        if finish.digest ~= digest then
            table.insert(finishes, finish)
        end
    end

    table.insert(finishes, { digest = digest, finished_at = finished_at })
    self:setPendingFinishes(finishes)
end

function Settings:sentHighlights(digest)
    local sent = self:get("highlights_sent", {})

    return sent[digest] or {}
end

function Settings:markHighlightsSent(digest, fingerprints)
    local sent = self:get("highlights_sent", {})
    local book = sent[digest] or {}

    for external_id, fingerprint in pairs(fingerprints) do
        book[external_id] = fingerprint
    end

    sent[digest] = book
    self:set("highlights_sent", sent)
end

function Settings:hasSentDetails(digest)
    local sent = self:get("details_sent", {})

    return sent[digest] == true
end

function Settings:markDetailsSent(digest)
    local sent = self:get("details_sent", {})
    sent[digest] = true
    self:set("details_sent", sent)
end

return Settings
