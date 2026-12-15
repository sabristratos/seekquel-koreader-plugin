local UIManager = require("ui/uimanager")
local logger = require("logger")
local _ = require("gettext")

local Library = {}

local BOOK_EXTENSIONS = {
    epub = true,
    pdf = true,
    mobi = true,
    azw = true,
    azw3 = true,
    fb2 = true,
    cbz = true,
    djvu = true,
}

local MAX_FILES = 5000
local MAX_DEPTH = 8
local CHUNK_SIZE = 500
local ITEMS_PER_TICK = 8
local TICK_SECONDS = 0.05
local MAX_TEXT_LENGTH = 1000
local SERVICE_UNAVAILABLE_STATUS = 503

Library.BOOK_EXTENSIONS = BOOK_EXTENSIONS
Library.CHUNK_SIZE = CHUNK_SIZE

function Library.dependencies()
    local lfs = require("libs/libkoreader-lfs")
    local util = require("util")
    local ok, DocSettings = pcall(require, "docsettings")

    return {
        lfs = lfs,
        partialMD5 = util.partialMD5,
        docSettings = ok and DocSettings or nil,
        homeDirectory = function()
            return G_reader_settings and G_reader_settings:readSetting("home_dir") or nil
        end,
    }
end

local function trimmed(value)
    if type(value) ~= "string" then
        return nil
    end

    local text = value:gsub("\n", ", "):gsub("^%s+", ""):gsub("%s+$", "")

    if text == "" then
        return nil
    end

    return text:sub(1, MAX_TEXT_LENGTH)
end

local function extensionOf(name)
    return (name:match("%.([^.]+)$") or ""):lower()
end

function Library.isBookFile(name)
    return BOOK_EXTENSIONS[extensionOf(name)] == true
end

function Library.properties(deps, path)
    if deps.docSettings == nil then
        return nil, nil, nil
    end

    local ok, title, authors, identifiers = pcall(function()
        if not deps.docSettings:hasSidecarFile(path) then
            return nil, nil, nil
        end

        local settings = deps.docSettings:open(path)
        local custom = settings:readSetting("custom_props") or {}
        local props = settings:readSetting("doc_props") or {}

        return custom.title or props.title, custom.authors or props.authors, props.identifiers
    end)

    if not ok then
        return nil, nil, nil
    end

    return trimmed(title), trimmed(authors), trimmed(identifiers)
end

function Library.entry(deps, path, name)
    local ok, digest = pcall(deps.partialMD5, path)

    if not ok or type(digest) ~= "string" or digest == "" then
        return nil
    end

    local title, authors, identifiers = Library.properties(deps, path)

    return {
        document = digest,
        title = title,
        authors = authors,
        filename = name,
        identifiers = identifiers,
        format = extensionOf(name),
    }
end

function Library.chunks(entries)
    local groups = {}

    for index, entry in ipairs(entries) do
        local group = math.floor((index - 1) / CHUNK_SIZE) + 1

        groups[group] = groups[group] or {}
        table.insert(groups[group], entry)
    end

    return groups
end

function Library.scan(deps, onDone)
    local home = deps.homeDirectory()

    if home == nil then
        onDone(nil)

        return
    end

    local pending = { { path = home, depth = 0 } }
    local entries = {}
    local seen = {}
    local examined = 0

    local function visit(item)
        local ok, iterator, state, first = pcall(deps.lfs.dir, item.path)

        if not ok then
            return
        end

        for name in iterator, state, first do
            if name:sub(1, 1) ~= "." then
                local path = item.path .. "/" .. name
                local attributes = deps.lfs.attributes(path)

                if attributes ~= nil and attributes.mode == "directory" then
                    if item.depth < MAX_DEPTH and extensionOf(name) ~= "sdr" then
                        table.insert(pending, { path = path, depth = item.depth + 1 })
                    end
                elseif attributes ~= nil and attributes.mode == "file" and Library.isBookFile(name) then
                    table.insert(pending, { path = path, name = name })
                end
            end
        end
    end

    local function step()
        local handled = 0

        while handled < ITEMS_PER_TICK and #pending > 0 and examined < MAX_FILES do
            local item = table.remove(pending)

            handled = handled + 1

            if item.name == nil then
                visit(item)
            else
                examined = examined + 1

                local entry = Library.entry(deps, item.path, item.name)

                if entry ~= nil then
                    local held = seen[entry.document]

                    if held == nil then
                        seen[entry.document] = entry
                        table.insert(entries, entry)
                    elseif held.title == nil and entry.title ~= nil then
                        held.title = entry.title
                        held.authors = entry.authors
                        held.identifiers = entry.identifiers
                    end
                end
            end
        end

        if #pending == 0 or examined >= MAX_FILES then
            onDone(entries)

            return
        end

        UIManager:scheduleIn(TICK_SECONDS, step)
    end

    step()
end

local Methods = {}

function Methods:libraryAvailable()
    local features = self.api:features()

    return features ~= nil and features.library == true
end

function Methods:sendBookList()
    if not self.api:isConfigured() then
        return
    end

    if self:blockedBy(self:syncObstacle()) then
        return
    end

    self.api:clearBackoff()

    if not self:libraryAvailable() then
        self:notify(_("Adding every book from this device is not available on your account yet."))

        return
    end

    self:notify(_("Looking through your books. This can take a minute."))

    Library.scan(Library.dependencies(), function(entries)
        if entries == nil or #entries == 0 then
            self:notify(_("No books found in your home folder."))

            return
        end

        self:uploadBookList(entries)
    end)
end

function Methods:uploadBookList(entries)
    local listed = 0

    for _index, group in ipairs(Library.chunks(entries)) do
        local body, status = self.api:pushLibrary(group)

        if body == nil then
            logger.warn("Seekquel: could not send the book list", tostring(status))

            if status == SERVICE_UNAVAILABLE_STATUS then
                self:notify(_("Adding every book from this device is not available on your account yet."))
            else
                self:notify(_("Could not send your book list. Try again when you are online."))
            end

            return
        end

        local data = body.data or {}

        listed = listed + (tonumber(data.listed) or 0)
    end

    if listed == 0 then
        self:notify(_("Seekquel already has every book on this device."))

        return
    end

    self:notify(_("Sent your book list. Open Seekquel to add them."))
end

function Library.attach(plugin)
    for name, value in pairs(Methods) do
        plugin[name] = value
    end
end

return Library
