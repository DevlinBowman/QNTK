-- Encodes detached plain Lua data into a bounded, non-executable binary format.
-- Adapted from Quali’s plain-data transport for the standalone QNTK companion.

local Codec = { MAX_BYTES = 1024 * 1024, MAX_DEPTH = 64, MAX_ENTRIES = 200000 }
local NIL_TAG, FALSE_TAG, TRUE_TAG, MAP_TAG, STRING_TAG, NUMBER_TAG = ("zftmsn"):byte(1, 6)

local function limits(options)
  options = options or {}
  return {
    max_bytes = options.max_bytes or Codec.MAX_BYTES,
    max_depth = options.max_depth or Codec.MAX_DEPTH,
    max_entries = options.max_entries or Codec.MAX_ENTRIES,
  }
end

local function unsigned32(value)
  return string.char(
    math.floor(value / 16777216) % 256,
    math.floor(value / 65536) % 256,
    math.floor(value / 256) % 256,
    value % 256)
end

local function key_rank(value)
  local kind = type(value)
  if kind == "number" then return 1 end
  if kind == "string" then return 2 end
  if kind == "boolean" then return 3 end
  return nil
end

local function compare_keys(first, second)
  local first_rank, second_rank = key_rank(first), key_rank(second)
  if first_rank ~= second_rank then return first_rank < second_rank end
  if first_rank == 3 then return first == false and second == true end
  return first < second
end

local function append(context, value)
  context.bytes = context.bytes + #value
  if context.bytes > context.max_bytes then return nil, "encoded data is too large" end
  context.chunks[#context.chunks + 1] = value
  return true
end

local encode_value

local function encode_table(value, context, depth)
  if depth > context.max_depth then return nil, "encoded data is too deeply nested" end
  if getmetatable(value) ~= nil then return nil, "encoded data contains a metatable" end
  if context.visiting[value] then return nil, "encoded data contains a reference cycle" end
  context.visiting[value] = true
  local keys = {}
  for key in pairs(value) do
    if not key_rank(key) then
      context.visiting[value] = nil
      return nil, "encoded table contains an unsupported key"
    end
    keys[#keys + 1] = key
  end
  if #keys > 1 then table.sort(keys, compare_keys) end
  context.entries = context.entries + #keys
  if context.entries > context.max_entries then
    context.visiting[value] = nil
    return nil, "encoded data contains too many entries"
  end
  local ok, reason = append(context, "m" .. unsigned32(#keys))
  if not ok then context.visiting[value] = nil; return nil, reason end
  for _, key in ipairs(keys) do
    ok, reason = encode_value(key, context, depth + 1)
    if not ok then context.visiting[value] = nil; return nil, reason end
    ok, reason = encode_value(value[key], context, depth + 1)
    if not ok then context.visiting[value] = nil; return nil, reason end
  end
  context.visiting[value] = nil
  return true
end

encode_value = function(value, context, depth)
  local kind = type(value)
  if kind == "nil" then return append(context, "z") end
  if kind == "boolean" then return append(context, value and "t" or "f") end
  if kind == "string" then return append(context, "s" .. unsigned32(#value) .. value) end
  if kind == "number" then
    if value ~= value or value == math.huge or value == -math.huge then
      return nil, "encoded data contains a non-finite number"
    end
    local encoded = string.format("%.17g", value)
    return append(context, "n" .. unsigned32(#encoded) .. encoded)
  end
  if kind == "table" then return encode_table(value, context, depth) end
  return nil, "encoded data contains unsupported " .. kind
end

function Codec.encode(value, options)
  local configured = limits(options)
  local context = { chunks = {}, bytes = 0, entries = 0, visiting = {},
    max_bytes = configured.max_bytes, max_depth = configured.max_depth,
    max_entries = configured.max_entries }
  local ok, reason = encode_value(value, context, 1)
  if not ok then return nil, reason end
  return table.concat(context.chunks)
end

local function reader(data, options, checkpoint)
  local configured = limits(options)
  return { data = data, index = 1, entries = 0, checkpoint = checkpoint,
    max_bytes = configured.max_bytes, max_depth = configured.max_depth,
    max_entries = configured.max_entries }
end

local function take(context, length)
  local last = context.index + length - 1
  if length < 0 or last > #context.data then return nil, "encoded data ended early" end
  local value = context.data:sub(context.index, last)
  context.index = last + 1
  return value
end

local function read_unsigned32(context)
  local index = context.index
  local last = index + 3
  if last > #context.data then return nil, "encoded data ended early" end
  local first, second, third, fourth = context.data:byte(index, last)
  context.index = last + 1
  return first * 16777216 + second * 65536 + third * 256 + fourth
end

local decode_value

local function decode_map(context, depth)
  if depth > context.max_depth then return nil, "encoded data is too deeply nested" end
  if context.checkpoint then context.checkpoint(context.index - 1, #context.data) end
  local count, reason = read_unsigned32(context)
  if count == nil then return nil, reason end
  context.entries = context.entries + count
  if context.entries > context.max_entries then
    return nil, "encoded data contains too many entries"
  end
  local result = {}
  for _ = 1, count do
    local key
    key, reason = decode_value(context, depth + 1)
    if key == nil then return nil, reason or "encoded table contains a nil key" end
    if not key_rank(key) then return nil, "encoded table contains an unsupported key" end
    if result[key] ~= nil then return nil, "encoded table contains a duplicate key" end
    local value
    value, reason = decode_value(context, depth + 1)
    if reason then return nil, reason end
    if value == nil then return nil, "encoded table contains a nil value" end
    result[key] = value
  end
  return result
end

decode_value = function(context, depth)
  local tag = context.data:byte(context.index)
  if not tag then return nil, "encoded data ended early" end
  context.index = context.index + 1
  if tag == NIL_TAG then return nil end
  if tag == TRUE_TAG then return true end
  if tag == FALSE_TAG then return false end
  if tag == MAP_TAG then return decode_map(context, depth) end
  if tag ~= STRING_TAG and tag ~= NUMBER_TAG then return nil, "encoded data contains an unknown tag" end
  local length, reason = read_unsigned32(context)
  if length == nil then return nil, reason end
  local encoded
  encoded, reason = take(context, length)
  if encoded == nil then return nil, reason end
  if tag == STRING_TAG then return encoded end
  local number = tonumber(encoded)
  if not number or number ~= number or number == math.huge or number == -math.huge then
    return nil, "encoded data contains an invalid number"
  end
  return number
end

function Codec.decode(data, options, checkpoint)
  if type(data) ~= "string" or #data == 0 then
    return nil, "encoded data must be a non-empty string"
  end
  local context = reader(data, options, checkpoint)
  if #data > context.max_bytes then return nil, "encoded data is too large" end
  local value, reason = decode_value(context, 1)
  if reason then return nil, reason end
  if context.index ~= #data + 1 then return nil, "encoded data has trailing bytes" end
  return value
end

return Codec
