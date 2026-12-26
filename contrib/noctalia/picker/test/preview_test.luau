local check = require("../../check")
local Rows = require("../lib/rows")
local Request = require("../lib/request")

local function reply(value, result)
  return Rows.previewReply(result or { exitCode = 0, stdout = "{}" }, function()
    return value
  end)
end

check.test("rows accepts a preview argv with literal arguments", function()
  local decoded = {
    kind = "rows", source = {"rows"}, action = {"act"},
    preview = {"preview command", "a b"},
  }
  local merged = Request.merge(decoded, { rows = {} })
  check.eq(merged.preview, decoded.preview)
  for _, bad in { {"preview", 1}, true } do
    decoded.preview = bad
    check.eq(Request.merge(decoded, { rows = {} }), nil)
  end
  decoded.preview = false
  check.eq(Request.merge(decoded, { rows = {} }).preview, false)
end)

check.test("a capture can carry a text fallback", function()
  local value = {
    capture = {"window", "foreign identifier", "800", "600"},
    text = "terminal output\n",
  }
  check.eq(reply(value), value)
end)

check.test("plain text and borrowed images are valid independently", function()
  check.eq(reply({text = "line"}), {text = "line"})
  check.eq(reply({image = "/tmp/a b.png"}), {image = "/tmp/a b.png"})
end)

check.test("invalid capture cannot suppress usable text", function()
  check.eq(reply({capture = {"window", "id"}, text = "fallback"}), {text = "fallback"})
  check.eq(reply({capture = {"exec", "anything"}}), nil)
end)

check.test("unusable command replies never display output", function()
  local text = {text = "partial"}
  check.eq(reply(text, {exitCode = 1}), nil)
  check.eq(reply(text, {exitCode = 0, stdoutTruncated = true}), nil)
  check.eq(reply(text, {exitCode = 0, timedOut = true}), nil)
  check.eq(reply(nil), nil)
end)

check.test("preferring text drops the other forms only when there is text", function()
  local both = {capture = {"window", "id", "800", "600"}, image = "/tmp/a.png", text = "line"}
  check.eq(Rows.previewForm(both, true), {text = "line"})
  check.eq(Rows.previewForm(both, false), both)
  local capture = {capture = {"window", "id", "800", "600"}}
  check.eq(Rows.previewForm(capture, true), capture)
  check.eq(Rows.previewForm(nil, true), nil)
end)

check.done("preview")
