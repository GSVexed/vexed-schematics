-- Bounded memory, unlimited sequential parts. No truncating match-duration limit.
local Writer = {}
Writer.__index = Writer
local function call(stage, fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then error("[VD " .. stage .. "] " .. tostring(result), 0) end
    return result
end
function Writer.adler(bytes, a, b)
    a, b = a or 1, b or 0
    for first = 1, #bytes, 4096 do
        for i = first, math.min(first + 4095, #bytes) do
            a = a + string.byte(bytes, i)
            b = b + a
        end
        a, b = a % 65521, b % 65521
    end
    return b * 65536 + a, a, b
end
function Writer.new(api, prefix, header, clock)
    local self = setmetatable({api = api, prefix = prefix, clock = clock, parts = {},
        pending = {}, pendingBytes = 0, seq = 0, totalBytes = 0, totalRecords = 0,
        maxPartBytes = 2 * 1024 * 1024, flushBytes = 32768, complete = false,
        lastFlush = clock(), lastCheckpoint = -math.huge, closed = false}, Writer)
    self.header = header
    self:emit(header)
    self:checkpoint({phase = "starting"})
    return self
end
function Writer:emit(value)
    if self.closed then return end
    value.seq = self.seq + 1
    local line = call("encode record", self.api.encode, value) .. "\n"
    self.seq = self.seq + 1
    self.pending[#self.pending + 1] = line
    self.pendingBytes = self.pendingBytes + #line
    if self.pendingBytes >= self.flushBytes then self:flush() end
end
function Writer:flush()
    if self.pendingBytes == 0 then return end
    local data = table.concat(self.pending)
    local part = self.parts[#self.parts]
    local newPart = not part or (part.bytes > 0 and part.bytes + #data > self.maxPartBytes)
    if newPart then
        if part then part.closed = true end
        part = {name = self.prefix .. string.format("_p%06d.jsonl", #self.parts + 1),
            bytes = 0, records = 0, adler32 = 1, a = 1, b = 0, closed = false}
        -- Some executor file APIs reject empty writes. Create with real data.
        call("create part", self.api.write, part.name, data)
        self.parts[#self.parts + 1] = part
    else
        -- Do not retry uncertain append failures: an append may have partially succeeded.
        call("append part", self.api.append, part.name, data)
    end
    local checksum, a, b = Writer.adler(data, part.a, part.b)
    part.adler32, part.a, part.b = checksum, a, b
    part.bytes, part.records = part.bytes + #data, part.records + #self.pending
    self.totalBytes, self.totalRecords = self.totalBytes + #data, self.totalRecords + #self.pending
    self.pending, self.pendingBytes, self.lastFlush = {}, 0, self.clock()
end
function Writer:checkpoint(status)
    self:flush()
    local parts = {}
    for _, p in ipairs(self.parts) do
        parts[#parts + 1] = {name = p.name, bytes = p.bytes, records = p.records,
            adler32 = p.adler32, closed = p.closed}
    end
    local document = {schema = "VD_MATCH_CAPTURE_MANIFEST_V2", prefix = self.prefix,
        header = self.header, complete = self.complete, parts = parts, status = status,
        total_bytes = self.totalBytes, total_records = self.totalRecords, last_seq = self.seq}
    local data = call("encode manifest", self.api.encode, document)
    -- Preserve a separate checkpoint if a later manifest write is interrupted.
    call("write backup manifest", self.api.write, self.prefix .. "_manifest.backup.json", data)
    call("write primary manifest", self.api.write, self.prefix .. "_manifest.json", data)
    self.lastCheckpoint = self.clock()
end
function Writer:tick(status)
    if self.closed then return end
    if self.clock() - self.lastFlush >= 0.5 then self:flush() end
    if self.clock() - self.lastCheckpoint >= 5 then self:checkpoint(status) end
end
function Writer:finish(summary)
    if self.closed then return end
    self:emit(summary)
    self:flush()
    if self.parts[#self.parts] then self.parts[#self.parts].closed = true end
    self.complete = true
    self:checkpoint(summary)
    self.closed = true
end
return Writer
