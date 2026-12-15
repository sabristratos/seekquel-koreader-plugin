package.path = "/plugin/seekquel.koplugin/?.lua;/plugin/spec/?.lua;" .. package.path

require("stubs")

local UIManager = require("ui/uimanager")
local harness = require("harness")

UIManager.scheduleIn = function(_, _, task)
    task()
end

local Library = require("seekquel_library")

local check = harness.check
local step = harness.step

local tree = {
    ["/home"] = { "a.epub", "b.PDF", "notes.txt", ".hidden.epub", "shelf", "a.sdr" },
    ["/home/shelf"] = { "c.mobi", "copy-of-a.epub" },
    ["/home/a.sdr"] = { "metadata.epub.lua" },
}

local modes = {
    ["/home/shelf"] = "directory",
    ["/home/a.sdr"] = "directory",
}

local digests = {
    ["/home/a.epub"] = "digest-a",
    ["/home/b.PDF"] = "digest-b",
    ["/home/shelf/c.mobi"] = "digest-c",
    ["/home/shelf/copy-of-a.epub"] = "digest-a",
}

local sidecars = {
    ["/home/a.epub"] = { doc_props = { title = " Alpha ", authors = "One\nTwo", identifiers = "urn:isbn:9780441172719\nuuid:x" } },
    ["/home/b.PDF"] = { custom_props = { title = "Beta Custom" }, doc_props = { title = "Beta" } },
}

local function dependencies(home)
    return {
        lfs = {
            dir = function(path)
                local names = tree[path] or {}
                local index = 0

                return function()
                    index = index + 1

                    return names[index]
                end
            end,
            attributes = function(path)
                return { mode = modes[path] or "file" }
            end,
        },
        partialMD5 = function(path)
            return digests[path]
        end,
        docSettings = {
            hasSidecarFile = function(_, path)
                return sidecars[path] ~= nil
            end,
            open = function(_, path)
                return {
                    readSetting = function(_, key)
                        return sidecars[path][key]
                    end,
                }
            end,
        },
        homeDirectory = function()
            return home
        end,
    }
end

step("A scan lists the books under the home folder once each")

do
    local found
    Library.scan(dependencies("/home"), function(entries)
        found = entries
    end)

    local byDigest = {}

    for _, entry in ipairs(found) do
        byDigest[entry.document] = entry
    end

    check("three distinct books are found", #found == 3, #found)
    check("a second copy of one file is listed once", byDigest["digest-a"] ~= nil)
    check("a plain text file is not a book", byDigest["digest-notes"] == nil)
    check("a title is trimmed", byDigest["digest-a"].title == "Alpha", byDigest["digest-a"].title)
    check("authors on separate lines are joined", byDigest["digest-a"].authors == "One, Two", byDigest["digest-a"].authors)
    check("a title the reader typed wins", byDigest["digest-b"].title == "Beta Custom", byDigest["digest-b"].title)
    check("a book with no sidecar still lists its file name", byDigest["digest-c"].filename == "c.mobi" and byDigest["digest-c"].title == nil)
    check("extensions are matched in any case", Library.isBookFile("b.PDF"))
    check("the file's own identifiers travel with the book", byDigest["digest-a"].identifiers == "urn:isbn:9780441172719, uuid:x", byDigest["digest-a"].identifiers)
    check("a book with no identifiers sends none", byDigest["digest-b"].identifiers == nil)
    check("the file type is the lowercase extension", byDigest["digest-b"].format == "pdf" and byDigest["digest-c"].format == "mobi", byDigest["digest-b"].format)
end

step("A reader with no home folder gets no list")

do
    local result = "unset"
    Library.scan(dependencies(nil), function(entries)
        result = entries
    end)

    check("the scan reports nothing", result == nil)
end

step("A long list is sent in bounded groups")

do
    local entries = {}

    for index = 1, Library.CHUNK_SIZE * 2 + 1 do
        entries[index] = { document = "d" .. index }
    end

    local groups = Library.chunks(entries)

    check("three groups", #groups == 3, #groups)
    check("no group is over the limit", #groups[1] == Library.CHUNK_SIZE and #groups[3] == 1)
end

harness.report()
