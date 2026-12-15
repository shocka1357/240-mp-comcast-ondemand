-- Classic Comcast i-Guide & DVR/On Demand Playback Overlays for 240-MP
--
-- Implements two authentic Motorola DCT / Comcast overlays:
--   1. Classic Comcast i-Guide Royal-Blue Lower-Third Info Banner
--      (Header with Show/Movie title + Channel/Source | Clock, lower royal-blue
--       body with time slot/progress, white-bordered TV/MPAA rating box, 2-line
--       wrapped program synopsis, slim seek bar, and interactive Audio /
--       Subtitles / Crop / Skip / Stop pill controls).
--   2. Classic Comcast DVR / On Demand Green-Bar Transport / Scrubbing Bar
--      (Slim dark-teal title header + iconic white ON play-in-O / LIVE / YT badge,
--       glossy blue transport bar with 0:00 .. total runtime and full green bar
--       with bright white vertical playhead, plus hanging blue transport tab
--       showing current timestamp + recessed Play/Pause/FF/REW icon box).
--
-- Preserves all 240-MP controls: Seek, Play/Pause, Skip Intro/Credits, Audio,
-- Subtitles, Crop, Playlist Prev/Next, Stop, and volume-bar coexistence.

local assdraw  = require 'mp.assdraw'
local mp_utils = require 'mp.utils'

-- ── Optional external subtitle-name map ──────────────────────────────────────
local subinfo = {}
do
    local path = mp.get_opt("subinfo-file")
    if path and path ~= "" then
        local f = io.open(path, "r")
        if f then
            local parsed = mp_utils.parse_json(f:read("*a") or "")
            f:close()
            if type(parsed) == "table" then subinfo = parsed end
        end
    end
end

-- ── Structured playback metadata (JSON file + script-opts + IPC updates) ─────
local meta = {
    title         = "",
    subtitle      = "",
    channel_label = "",
    source_badge  = "",
    time_slot     = "",
    rating        = "",
    summary       = "",
    year          = "",
    duration_ms   = 0,
    is_live       = false,
}

local function apply_meta_table(tbl)
    if type(tbl) ~= "table" then return end
    if type(tbl.title) == "string"         then meta.title         = tbl.title         end
    if type(tbl.subtitle) == "string"      then meta.subtitle      = tbl.subtitle      end
    if type(tbl.channel_label) == "string" then meta.channel_label = tbl.channel_label end
    if type(tbl.source_badge) == "string"  then meta.source_badge  = tbl.source_badge  end
    if type(tbl.time_slot) == "string"     then meta.time_slot     = tbl.time_slot     end
    if type(tbl.rating) == "string"        then meta.rating        = tbl.rating        end
    if type(tbl.summary) == "string"       then meta.summary       = tbl.summary       end
    if tbl.year ~= nil                     then meta.year          = tostring(tbl.year) end
    if tonumber(tbl.duration_ms)           then meta.duration_ms   = tonumber(tbl.duration_ms) end
    if tbl.is_live ~= nil                  then meta.is_live       = (tbl.is_live == true or tbl.is_live == "1" or tbl.is_live == "true") end
end

local function load_meta_from_opts()
    local path = mp.get_opt("osdmeta-file")
    if path and path ~= "" then
        local f = io.open(path, "r")
        if f then
            local parsed = mp_utils.parse_json(f:read("*a") or "")
            f:close()
            apply_meta_table(parsed)
        end
    end

    -- Direct script-opts overrides (useful for CLI/test launches as well).
    local function opt_any(...)
        local n = select("#", ...)
        for i = 1, n do
            local key = select(i, ...)
            local v = mp.get_opt(key)
            if v and v ~= "" then return v end
        end
        return nil
    end

    local t = opt_any("osc-title", "title")
    if t then meta.title = t end
    local sub = opt_any("osc-subtitle", "subtitle")
    if sub then meta.subtitle = sub end
    local ch = opt_any("osc-channel_label", "osc-channel-label", "channel_label")
    if ch then meta.channel_label = ch end
    local sb = opt_any("osc-source_badge", "osc-source-badge", "source_badge")
    if sb then meta.source_badge = sb end
    local ts = opt_any("osc-time_slot", "osc-time-slot", "time_slot")
    if ts then meta.time_slot = ts end
    local rt = opt_any("osc-rating", "rating")
    if rt then meta.rating = rt end
    local sm = opt_any("osc-summary", "summary")
    if sm then meta.summary = sm end
    local il = opt_any("osc-is_live", "osc-is-live", "is_live")
    if il then meta.is_live = (il == "1" or il == "true") end
end

load_meta_from_opts()

-- ── Script state & options ───────────────────────────────────────────────────
local osd_mode      = "none" -- "none" | "info" | "transport"
local focus_row     = 1      -- 0: Seek Bar, 1: Interactive Buttons (in "info" mode)
local focus_btn     = 1
local update_timer  = nil
local idle_timer    = nil
local trick_timer   = nil
local skip_active   = false
local last_trick    = ""     -- "REW" | "FF" | ""
local keys_bound    = false

local SEEK_SECONDS       = 10
local INFO_TIMEOUT       = 5.5
local STARTUP_TIMEOUT    = 4.0
local TRANSPORT_TIMEOUT  = 4.0
local PAUSED_TIMEOUT     = 7.0

local sub_cycle        = mp.get_opt("sub-cycle") == "1"
local audio_cycle      = mp.get_opt("audio-cycle") == "1"
local hide_crop        = mp.get_opt("hide-crop") == "1"
local transcode_offset = tonumber(mp.get_opt("transcode-offset") or "0") or 0
local no_startup_osd   = mp.get_opt("osc-no-startup-banner") == "1"

-- Optional deterministic overrides for headless screenshot/visual testing only
local preview_clock    = mp.get_opt("osc-preview-clock")
local preview_pos      = tonumber(mp.get_opt("osc-preview-pos") or "")
local preview_dur      = tonumber(mp.get_opt("osc-preview-dur") or "")
local preview_audio    = mp.get_opt("osc-preview-audio")
local preview_sub      = mp.get_opt("osc-preview-sub")

-- ── Color Palettes in ASS BGR (&HBBGGRR&) format ─────────────────────────────
-- Shared
local C_WHITE          = "&HFFFFFF&"
local C_SOFT_WHITE     = "&HFCF7F4&" -- #F4F7FC
local C_DARK_TEXT      = "&H1C1511&" -- #11151C
local C_SHADOW         = "&H280E03&" -- #030E28

-- Overlay 1: Classic Comcast i-Guide Royal-Blue Lower-Third Info Banner
local IG_OUTER_DARK    = "&H361305&" -- #051336
local IG_HDR_HILITE    = "&HFAAC72&" -- #72ACFA top glossy edge
local IG_HDR_BAND0     = "&HE26C2C&" -- #2C6CE2 bright upper sheen
local IG_HDR_BAND1     = "&HD0581D&" -- #1D58D0 classic royal blue
local IG_HDR_BAND2     = "&HBA4714&" -- #1447BA deeper royal blue
local IG_HDR_BAND3     = "&HA0390E&" -- #0E39A0 bottom of header bar
local IG_DIV_DARK      = "&H3E1505&" -- #05153E crisp header/body separator
local IG_DIV_HILITE    = "&HD86C34&" -- #346CD8 subtle body top sheen
local IG_BODY_BAND0    = "&HB64011&" -- #1140B6 rich body upper blue
local IG_BODY_BAND1    = "&HA2350D&" -- #0D35A2 rich body mid blue
local IG_BODY_BAND2    = "&H8C2B0A&" -- #0A2B8C rich body lower blue
local IG_BODY_BAND3    = "&H742207&" -- #072274 subtle bottom depth
local IG_SIDE_RIM      = "&HD06A32&" -- #326AD0 side vertical bevel
local IG_MUTED         = "&HFCE0CA&" -- #CAE0FC muted blue metadata text
local IG_PILL_BLUE     = "&H9E4B1D&" -- #1D4B9E flat i-Guide pill fill
local IG_PILL_RIM      = "&HE4BC9F&" -- #9FBCE4 pill border
local IG_YELLOW_FILL   = "&H86ECF8&" -- #F8EC86 Comcast butter-yellow focus
local IG_RATING_BG     = "&H8C2B0A&" -- #0A2B8C inside TV rating box
local IG_BAR_BG        = "&H5E1E07&" -- #071E5E recessed slim bar
local IG_BAR_GREEN     = "&H489C18&" -- #189C48 classic green fill

-- Overlay 2: Classic Comcast DVR / On Demand Green-Bar Transport / Scrubbing Bar
local TR_OUTER_DARK    = "&H221404&" -- #041422 dark outer border
local TR_TEAL_RIM      = "&H94742E&" -- #2E7494 top teal highlight bevel
local TR_TEAL_BAND0    = "&H6C4D0E&" -- #0E4D6C top dark-teal sheen
local TR_TEAL_BAND1    = "&H5A3E0A&" -- #0A3E5A mid dark-teal
local TR_TEAL_BAND2    = "&H442D07&" -- #072D44 bottom dark-teal
local TR_MID_HILITE    = "&HE2A65A&" -- #5AA6E2 bright blue bevel under header
local TR_MID_BAND0     = "&HCC873E&" -- #3E87CC glossy blue top sheen
local TR_MID_BAND1     = "&HB4641E&" -- #1E64B4 glossy blue upper-mid
local TR_MID_BAND2     = "&H964B11&" -- #114B96 glossy blue lower-mid
local TR_MID_BAND3     = "&H78380B&" -- #0B3878 glossy blue bottom
local TR_MID_BOT_RIM   = "&HB86E2C&" -- #2C6EB8 bottom highlight rim
local TR_GRN_GROOVE    = "&H142605&" -- #052614 dark green groove border
local TR_GRN_TOP       = "&H50A820&" -- #20A850 green track top sheen
local TR_GRN_MID       = "&H367E0E&" -- #0E7E36 iconic Comcast green body
local TR_GRN_BOT       = "&H265A08&" -- #085A26 green track bottom shade
local TR_GRN_PLAY_TOP  = "&H5EC028&" -- #28C05E played portion top highlight
local TR_GRN_PLAY_MID  = "&H449616&" -- #169644 played portion mid emerald
local TR_GRN_PLAY_BOT  = "&H30720C&" -- #0C7230 played portion bottom shade
local TR_PLAYHEAD_GLOW = "&HD4F2C4&" -- #C4F2D4 subtle white-green playhead glow
local TR_TAB_RIM       = "&HC89050&" -- #5090C8 hanging tab rim
local TR_TAB_BAND0     = "&HAE6522&" -- #2265AE tab upper blue
local TR_TAB_BAND1     = "&H924D16&" -- #164D92 tab center blue
local TR_TAB_BAND2     = "&HB66C2A&" -- #2A6CB6 tab bottom sheen
local TR_BOX_BG        = "&H4C3006&" -- #06304C recessed transport icon box
local TR_BOX_SHADOW    = "&H2C1A03&" -- #031A2C recessed box top/left shadow
local TR_BOX_HILITE    = "&HBA8846&" -- #4688BA recessed box bottom/right rim
local TR_LIVE_RED      = "&H2B2BE6&" -- #E62B2B live dot red

local A_OPAQUE         = "&H00&"
local A_SLIGHT         = "&H0A&" -- ~96% opacity crisp cable broadcast overlay
local A_BODY           = "&H0E&" -- ~94% opacity classic royal-blue banner
local A_GLOW           = "&H78&"

-- ── Helper functions ─────────────────────────────────────────────────────────
local function ass_escape(s)
    if not s then return "" end
    return tostring(s):gsub("\\", "\\\\"):gsub("{", "\\{"):gsub("}", "\\}")
end

local function trim(s)
    if not s then return "" end
    return (tostring(s):gsub("^%s+", ""):gsub("%s+$", ""))
end

local GENERIC_FILENAMES = {
    file = true, start = true, index = true, master = true,
    stream = true, video = true, playlist = true,
}

local function sanitize_title(raw)
    local s = trim(raw):gsub("[\r\n\t]+", " "):gsub("%s+", " ")
    if s == "" then return "" end

    -- Strip raw URLs or Plex/API query strings defensively
    if s:match("^https?://") or s:match("^rtsp://") or s:match("^rtmp://") then
        s = s:gsub("%?.*$", "")
        s = s:match("([^/]+)$") or ""
    elseif s:find("?", 1, true) and (
        s:find("X%-Plex%-") or s:find("x%-plex%-") or
        s:find("ApiKey=")   or s:find("api_key=") or s:find("token=")
    ) then
        s = trim(s:gsub("%?.*$", ""))
    end

    -- Reject generic Plex/HLS stream filenames if a raw URL basename leaked
    local stem = s:lower():match("^([a-z0-9_%-]+)%.[a-z0-9]+$")
    if stem and GENERIC_FILENAMES[stem] then
        return ""
    end
    return s
end

local function get_clean_title()
    local t = sanitize_title(meta.title)
    if t ~= "" then return t end

    local prop = sanitize_title(mp.get_property("media-title", "") or "")
    if prop ~= "" then return prop end

    local ch = trim(meta.channel_label)
    if ch ~= "" then return ch end
    return "On Demand"
end

-- Title for the green transport bar: combines show + SxxExx episode when present
local function get_transport_title()
    local base = get_clean_title()
    local sub  = trim(meta.subtitle)
    if sub ~= "" and sub:match("^S%d+E%d+") then
        return base .. "  —  " .. sub
    end
    return base
end

local function get_channel_label()
    local ch = trim(meta.channel_label)
    if ch ~= "" then return ch end
    if meta.is_live then return "LIVE TV" end
    return "ON DEMAND"
end

local function get_source_badge()
    local sb = trim(meta.source_badge):upper()
    if sb ~= "" then return sb end
    if meta.is_live then return "LIVE" end
    local ch = get_channel_label():upper()
    if ch:find("YOUTUBE", 1, true) then return "YT" end
    return "ON"
end

local function get_local_clock()
    if preview_clock and preview_clock ~= "" then
        return preview_clock
    end
    local t = os.date("*t")
    if not t then return "" end
    local h = t.hour % 12
    if h == 0 then h = 12 end
    local suffix = (t.hour >= 12) and "pm" or "am"
    return string.format("%d:%02d%s", h, t.min, suffix)
end

local function format_time(seconds)
    if not seconds or seconds < 0 then seconds = 0 end
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = math.floor(seconds % 60)
    if h > 0 then
        return string.format("%d:%02d:%02d", h, m, s)
    else
        return string.format("%d:%02d", m, s)
    end
end

-- Compact runtime format for the Comcast green-bar right edge (e.g. 1:46 or 42:15)
local function format_transport_time(seconds)
    return format_time(seconds)
end

local function truncate_px(text, max_px, fs, bold)
    local s = trim(text)
    if s == "" then return "" end
    local char_w = fs * (bold and 0.53 or 0.48)
    local max_chars = math.max(4, math.floor(max_px / char_w))
    if #s <= max_chars then return s end
    if max_chars <= 3 then return s:sub(1, max_chars) end
    return trim(s:sub(1, max_chars - 3)) .. "..."
end

-- Word-wrap text into at most `max_lines` lines using per-line pixel widths.
local function wrap_lines(text, line_widths, fs, bold)
    local s = trim(text):gsub("[\r\n\t]+", " "):gsub("%s+", " ")
    if s == "" then return {} end

    local char_w = fs * (bold and 0.52 or 0.475)
    local words = {}
    for w in s:gmatch("%S+") do
        words[#words + 1] = w
    end

    local lines = {}
    local idx = 1
    local max_lines = #line_widths

    for line_no = 1, max_lines do
        if idx > #words then break end
        local max_chars = math.max(10, math.floor(line_widths[line_no] / char_w))
        local cur = ""

        while idx <= #words do
            local w = words[idx]
            local candidate = (cur == "") and w or (cur .. " " .. w)
            if #candidate <= max_chars then
                cur = candidate
                idx = idx + 1
            else
                if cur == "" then
                    -- Single very long word: hard-truncate
                    cur = w:sub(1, math.max(1, max_chars - 3)) .. "..."
                    idx = idx + 1
                end
                break
            end
        end

        -- If this is the last line and words remain, append clean ellipsis
        if line_no == max_lines and idx <= #words then
            if #cur + 3 <= max_chars then
                cur = cur .. "..."
            else
                local cut = cur:sub(1, math.max(1, max_chars - 3))
                -- Prefer breaking cleanly on a space if it doesn't shorten too much
                local last_sp = cut:match("^(.*)%s+%S*$")
                if last_sp and #last_sp >= math.floor(max_chars * 0.6) then
                    cut = last_sp
                end
                cut = cut:gsub("[%s%p]+$", "")
                cur = cut .. "..."
            end
        end

        lines[#lines + 1] = cur
    end

    return lines
end

local function get_audio_str()
    if preview_audio and preview_audio ~= "" then return preview_audio end
    local transcode_audio = mp.get_opt("transcode-audio")
    if transcode_audio and transcode_audio ~= "" then
        if transcode_audio == "Off" then return "None" end
        return (transcode_audio:gsub("_", " "))
    end

    local id = mp.get_property_number("current-tracks/audio/id", 0)
    if id == 0 then return "None" end
    local title    = mp.get_property("current-tracks/audio/title", "") or ""
    local lang     = (mp.get_property("current-tracks/audio/lang",  "") or ""):upper()
    local codec    = (mp.get_property("current-tracks/audio/codec", "") or ""):upper()
    local channels = mp.get_property_number("current-tracks/audio/audio-channels", 0)
    local parts = {}
    if title ~= "" and not title:match("^https?://") then parts[#parts+1] = title end
    if lang  ~= "" then parts[#parts+1] = lang  end
    if codec ~= "" then parts[#parts+1] = codec end
    if channels > 0 then parts[#parts+1] = channels .. "ch" end
    if #parts == 0 then return "Default" end
    return table.concat(parts, " ")
end

local function get_sub_str()
    if preview_sub and preview_sub ~= "" then return preview_sub end
    local transcode_sub = mp.get_opt("transcode-sub")
    if transcode_sub and transcode_sub ~= "" then
        if transcode_sub == "Off" then return "Off" end
        return (transcode_sub:gsub("_", " "))
    end

    local id = mp.get_property_number("current-tracks/sub/id", 0)
    if id == 0 then return "Off" end
    local ext = mp.get_property("current-tracks/sub/external-filename", "") or ""
    if ext ~= "" and subinfo[ext] and subinfo[ext] ~= "" then
        return tostring(subinfo[ext])
    end
    local title = mp.get_property("current-tracks/sub/title", "") or ""
    local lang  = (mp.get_property("current-tracks/sub/lang",  "") or ""):upper()
    local codec = (mp.get_property("current-tracks/sub/codec", "") or ""):upper()
    local parts = {}
    if title ~= "" and not title:match("^https?://") then parts[#parts+1] = title end
    if lang  ~= "" then parts[#parts+1] = lang  end
    if codec ~= "" then parts[#parts+1] = codec end
    if #parts == 0 then return "On" end
    return table.concat(parts, " ")
end

local function get_transport_state()
    if last_trick == "REW" then return "REW" end
    if last_trick == "FF"  then return "FF"  end
    if mp.get_property_bool("pause", false) then return "PAUSE" end
    return "PLAY"
end

local function has_subtitle_tracks()
    if sub_cycle then return true end
    if preview_sub and preview_sub ~= "" then return true end
    local tracks = mp.get_property_native("track-list", {})
    for _, t in ipairs(tracks) do
        if t.type == "sub" then return true end
    end
    return false
end

local function has_playlist()
    return (mp.get_property_number("playlist-count", 1) or 1) > 1
end

local btn_actions = {
    function()
        if audio_cycle then
            mp.commandv("script-message", "cycle-audio")
        else
            mp.command("no-osd cycle audio")
        end
    end,
    function()
        if sub_cycle then
            mp.commandv("script-message", "cycle-sub")
        else
            mp.command("no-osd cycle sub")
        end
    end,
    function() mp.command("no-osd cycle-values panscan 0 1") end,
    function() mp.command("quit") end,
    function() mp.command("playlist-prev") end,
    function() mp.command("playlist-next") end,
}

local function build_left_btns(has_sub, has_pl, bar_w)
    local btns = {}
    if skip_active then
        btns[#btns + 1] = {
            label = "Skip",
            width = math.max(54, math.floor(bar_w * 0.105)),
            action = function() mp.commandv("script-message", "skip-segment") end
        }
    end
    btns[#btns + 1] = {label = "Audio", width = math.max(58, math.floor(bar_w * 0.112)), action = btn_actions[1]}
    if has_sub then
        btns[#btns + 1] = {label = "Subtitles", width = math.max(76, math.floor(bar_w * 0.148)), action = btn_actions[2]}
    end
    if not hide_crop then
        btns[#btns + 1] = {label = "Crop", width = math.max(52, math.floor(bar_w * 0.098)), action = btn_actions[3]}
    end
    if has_pl then
        btns[#btns + 1] = {label = "<", width = math.max(30, math.floor(bar_w * 0.055)), action = btn_actions[5]}
        btns[#btns + 1] = {label = ">", width = math.max(30, math.floor(bar_w * 0.055)), action = btn_actions[6]}
    end
    return btns
end

-- ── Duration & time position tracking ────────────────────────────────────────
local stable_duration = nil
mp.observe_property("duration", "number", function(_, value)
    if value and value > 0 and not stable_duration then
        stable_duration = value
    end
end)
mp.register_event("start-file", function() stable_duration = nil end)

local function get_playback_times()
    local total = preview_dur or stable_duration or (mp.get_property_number("duration", 0) or 0)
    if (not total or total <= 0) and meta.duration_ms and meta.duration_ms > 0 then
        total = meta.duration_ms / 1000.0
    end
    local pos = preview_pos
    if not pos then
        pos = (mp.get_property_number("time-pos", 0) or 0) + transcode_offset
    end
    if pos < 0 then pos = 0 end
    if total > 0 and pos > total then pos = total end
    local remain = math.max(0, total - pos)
    local progress = (total > 0) and math.min(1.0, math.max(0.0, pos / total)) or 0.0
    return pos, total, remain, progress
end

-- ── ASS Drawing Primitives ───────────────────────────────────────────────────
local function draw_rect(ass, x, y, w, h, fc, fa, bs, bc)
    if w <= 0 or h <= 0 then return end
    ass:new_event()
    ass:pos(x, y)
    if bs and bs > 0 then
        ass:append(string.format("{\\bord%g\\3c%s\\3a&H00&\\1c%s\\1a%s\\shad0}", bs, bc or fc, fc, fa))
    else
        ass:append(string.format("{\\bord0\\1c%s\\1a%s\\shad0}", fc, fa))
    end
    ass:draw_start()
    ass:rect_cw(0, 0, w, h)
    ass:draw_stop()
end

local function draw_round_rect(ass, x, y, w, h, r, fc, fa, bs, bc)
    if w <= 0 or h <= 0 then return end
    r = math.min(r, math.floor(w / 2), math.floor(h / 2))
    ass:new_event()
    ass:pos(x, y)
    if bs and bs > 0 then
        ass:append(string.format("{\\bord%g\\3c%s\\3a&H00&\\1c%s\\1a%s\\shad0}", bs, bc or fc, fc, fa))
    else
        ass:append(string.format("{\\bord0\\1c%s\\1a%s\\shad0}", fc, fa))
    end
    ass:draw_start()
    ass:round_rect_cw(0, 0, w, h, r)
    ass:draw_stop()
end

-- Rectangle rounded only on top corners or only on bottom corners
local function draw_half_round_rect(ass, x, y, w, h, r, round_top, fc, fa, bs, bc)
    if w <= 0 or h <= 0 then return end
    r = math.min(r, math.floor(w / 2), math.floor(h / 2))
    local c = math.floor(r * 0.5523)
    ass:new_event()
    ass:pos(x, y)
    if bs and bs > 0 then
        ass:append(string.format("{\\bord%g\\3c%s\\3a&H00&\\1c%s\\1a%s\\shad0}", bs, bc or fc, fc, fa))
    else
        ass:append(string.format("{\\bord0\\1c%s\\1a%s\\shad0}", fc, fa))
    end
    ass:draw_start()
    if round_top then
        ass:move_to(r, 0)
        ass:line_to(w - r, 0)
        ass:bezier_curve(w - r + c, 0, w, r - c, w, r)
        ass:line_to(w, h)
        ass:line_to(0, h)
        ass:line_to(0, r)
        ass:bezier_curve(0, r - c, r - c, 0, r, 0)
    else
        ass:move_to(0, 0)
        ass:line_to(w, 0)
        ass:line_to(w, h - r)
        ass:bezier_curve(w, h - r + c, w - r + c, h, w - r, h)
        ass:line_to(r, h)
        ass:bezier_curve(r - c, h, 0, h - r + c, 0, h - r)
        ass:line_to(0, 0)
    end
    ass:draw_stop()
end

-- Vertical banded gradient fill inside a rectangle (simulates classic glossy cable sheen)
local function draw_vgradient_rect(ass, x, y, w, h, bands, fa)
    local n = #bands
    if n == 0 or w <= 0 or h <= 0 then return end
    local cur_y = y
    for i = 1, n do
        local next_y = (i == n) and (y + h) or (y + math.floor(h * i / n))
        local bh = next_y - cur_y
        if bh > 0 then
            draw_rect(ass, x, cur_y, w, bh, bands[i], fa, 0, bands[i])
        end
        cur_y = next_y
    end
end

local function draw_text(ass, x, y, anchor, text, fs, fc, fa, bold, shadow)
    if not text or text == "" then return end
    local b  = bold and "\\b1" or "\\b0"
    local sh = shadow and ("\\shad1.5\\4c" .. C_SHADOW .. "\\4a&H18&") or "\\shad0"
    ass:new_event()
    ass:append(string.format(
        "{\\an%d\\pos(%d,%d)\\fnLiberation Sans%s\\fs%d\\1c%s\\1a%s%s\\bord0}%s",
        anchor, x, y, b, fs, fc, fa, sh, ass_escape(text)))
end

-- Vector circle (drawn via 4-segment cubic Bezier)
local function draw_circle(ass, cx, cy, r, fc, fa)
    local k = r * 0.5523
    ass:new_event()
    ass:pos(cx, cy)
    ass:append(string.format("{\\bord0\\1c%s\\1a%s\\shad0}", fc, fa))
    ass:draw_start()
    ass:move_to(0, -r)
    ass:bezier_curve(k, -r, r, -k, r, 0)
    ass:bezier_curve(r, k, k, r, 0, r)
    ass:bezier_curve(-k, r, -r, k, -r, 0)
    ass:bezier_curve(-r, -k, -k, -r, 0, -r)
    ass:draw_stop()
end

-- Vector triangle for crisp Play / FF / REW / ON-badge icons (font-independent)
local function draw_triangle(ass, x1, y1, x2, y2, x3, y3, fc, fa)
    ass:new_event()
    ass:pos(0, 0)
    ass:append(string.format("{\\bord0\\1c%s\\1a%s\\shad0}", fc, fa))
    ass:draw_start()
    ass:move_to(x1, y1)
    ass:line_to(x2, y2)
    ass:line_to(x3, y3)
    ass:draw_stop()
end

-- Classic Comcast white-bordered TV / Content Rating Box (e.g. TV / G, TV / 14, PG-13, R)
local function draw_rating_box(ass, right_x, top_y, box_h, rating_raw)
    local r = trim(rating_raw):upper()
    if r == "" then return 0 end

    local tv_sub = r:match("^TV[%-%s]*(.+)$")
    local is_tv  = (tv_sub ~= nil and tv_sub ~= "")
    local box_w  = box_h
    if not is_tv and #r >= 4 then
        box_w = math.floor(box_h * 1.55)
    elseif not is_tv and #r >= 2 then
        box_w = math.floor(box_h * 1.25)
    elseif is_tv and #tv_sub >= 3 then
        box_w = math.floor(box_h * 1.18)
    end

    local bx = right_x - box_w
    local bw = math.max(1.5, math.floor(box_h * 0.065))

    -- Subtle drop shadow behind rating box
    draw_round_rect(ass, bx + 2, top_y + 2, box_w, box_h, 3, IG_OUTER_DARK, "&H50&", 0, IG_OUTER_DARK)
    -- Crisp white-bordered classic cable rating box
    draw_round_rect(ass, bx, top_y, box_w, box_h, 3, IG_RATING_BG, A_OPAQUE, bw, C_WHITE)

    local cx = bx + math.floor(box_w / 2)
    if is_tv then
        local fs_tv  = math.max(8, math.floor(box_h * 0.38))
        local fs_val = math.max(9, math.floor(box_h * 0.52))
        draw_text(ass, cx, top_y + math.floor(box_h * 0.27), 5, "TV", fs_tv, C_WHITE, A_OPAQUE, true, false)
        draw_text(ass, cx, top_y + math.floor(box_h * 0.72), 5, tv_sub, fs_val, C_WHITE, A_OPAQUE, true, false)
    else
        local fs_mpaa = math.max(9, math.floor(box_h * (#r >= 4 and 0.40 or 0.48)))
        draw_text(ass, cx, top_y + math.floor(box_h * 0.52), 5, r, fs_mpaa, C_WHITE, A_OPAQUE, true, false)
    end

    return box_w
end

-- Classic Comcast "ON" logo badge (bold white O with tiny play triangle inside + bold N)
local function draw_on_badge(ass, right_x, cy, badge_h)
    local fs_n = math.max(13, math.floor(badge_h * 0.78))
    -- Liberation Sans cap height is ~0.72 * fs; match the O disc diameter to N's cap height
    local r    = math.max(5, math.floor(fs_n * 0.36))
    local n_w  = math.floor(fs_n * 0.62)
    local o_cx = right_x - n_w - r - 1

    -- Shadow + white O disc
    draw_circle(ass, o_cx + 1, cy + 1, r, TR_OUTER_DARK, "&H40&")
    draw_circle(ass, o_cx, cy, r, C_WHITE, A_OPAQUE)

    -- Cutout play triangle centered inside the O
    local tw = math.max(4, math.floor(r * 0.88))
    local th = math.max(4, math.floor(r * 1.00))
    local tx = o_cx - math.floor(tw * 0.35)
    draw_triangle(ass,
                  tx, cy - math.floor(th / 2),
                  tx + tw, cy,
                  tx, cy + math.floor(th / 2),
                  TR_TEAL_BAND1, A_OPAQUE)

    -- Crisp bold white N right next to the O
    draw_text(ass, o_cx + r + 1, cy + 1, 4, "N", fs_n, C_WHITE, A_OPAQUE, true, true)
    return (r * 2) + n_w + 4
end

-- Transport icon (Play / Pause / FF / REW) inside recessed dark box
local function draw_transport_icon(ass, cx, cy, ih, state)
    local half_h = math.max(4, math.floor(ih * 0.44))
    if state == "PAUSE" then
        local bar_w = math.max(3, math.floor(ih * 0.22))
        local gap   = math.max(3, math.floor(ih * 0.22))
        local x1 = cx - gap / 2 - bar_w
        local x2 = cx + gap / 2
        draw_rect(ass, math.floor(x1) + 1, cy - half_h + 1, bar_w, half_h * 2, TR_OUTER_DARK, "&H50&", 0)
        draw_rect(ass, math.floor(x2) + 1, cy - half_h + 1, bar_w, half_h * 2, TR_OUTER_DARK, "&H50&", 0)
        draw_rect(ass, math.floor(x1), cy - half_h, bar_w, half_h * 2, C_WHITE, A_OPAQUE, 0)
        draw_rect(ass, math.floor(x2), cy - half_h, bar_w, half_h * 2, C_WHITE, A_OPAQUE, 0)
    elseif state == "FF" then
        local tw = math.max(6, math.floor(ih * 0.44))
        local t1x = cx - tw
        local t2x = cx
        draw_triangle(ass, t1x + 1, cy - half_h + 1, t1x + tw + 1, cy + 1, t1x + 1, cy + half_h + 1, TR_OUTER_DARK, "&H50&")
        draw_triangle(ass, t2x + 1, cy - half_h + 1, t2x + tw + 1, cy + 1, t2x + 1, cy + half_h + 1, TR_OUTER_DARK, "&H50&")
        draw_triangle(ass, t1x, cy - half_h, t1x + tw, cy, t1x, cy + half_h, C_WHITE, A_OPAQUE)
        draw_triangle(ass, t2x, cy - half_h, t2x + tw, cy, t2x, cy + half_h, C_WHITE, A_OPAQUE)
    elseif state == "REW" then
        local tw = math.max(6, math.floor(ih * 0.44))
        local t1x = cx
        local t2x = cx + tw
        draw_triangle(ass, t1x + 1, cy - half_h + 1, t1x - tw + 1, cy + 1, t1x + 1, cy + half_h + 1, TR_OUTER_DARK, "&H50&")
        draw_triangle(ass, t2x + 1, cy - half_h + 1, t2x - tw + 1, cy + 1, t2x + 1, cy + half_h + 1, TR_OUTER_DARK, "&H50&")
        draw_triangle(ass, t1x, cy - half_h, t1x - tw, cy, t1x, cy + half_h, C_WHITE, A_OPAQUE)
        draw_triangle(ass, t2x, cy - half_h, t2x - tw, cy, t2x, cy + half_h, C_WHITE, A_OPAQUE)
    else
        -- Default: crisp white Play triangle ▶
        local tw = math.max(7, math.floor(ih * 0.62))
        local lx = cx - math.floor(tw * 0.42)
        draw_triangle(ass, lx + 1, cy - half_h + 1, lx + tw + 1, cy + 1, lx + 1, cy + half_h + 1, TR_OUTER_DARK, "&H50&")
        draw_triangle(ass, lx, cy - half_h, lx + tw, cy, lx, cy + half_h, C_WHITE, A_OPAQUE)
    end
end

-- ── OVERLAY 1: Classic Comcast i-Guide Royal-Blue Lower-Third Info Banner ────
local function draw_info_banner(ass, ww, wh)
    -- Full-width crisp rectangular classic i-Guide banner anchored near bottom
    local banner_w = math.floor(ww * 0.935)
    local banner_x = math.floor((ww - banner_w) / 2)
    local banner_h = math.floor(wh * 0.325)
    local banner_y = math.floor(wh * 0.962) - banner_h

    local pad_x    = math.max(14, math.floor(banner_w * 0.028))
    local lm       = banner_x + pad_x
    local rm       = banner_x + banner_w - pad_x
    local inner_w  = rm - lm

    local hdr_h    = math.max(26, math.floor(banner_h * 0.235))
    local div_h    = 2
    local body_y   = banner_y + hdr_h + div_h
    local body_h   = banner_h - hdr_h - div_h

    -- Outer dark frame shadow + crisp rectangular border
    draw_rect(ass, banner_x - 2, banner_y - 2, banner_w + 4, banner_h + 4, IG_OUTER_DARK, "&H30&", 0)
    draw_rect(ass, banner_x - 1, banner_y - 1, banner_w + 2, banner_h + 2, IG_OUTER_DARK, A_OPAQUE, 0)

    -- ── Top Glossy Royal-Blue Header Bar ─────────────────────────────
    draw_vgradient_rect(ass, banner_x, banner_y, banner_w, hdr_h,
                        {IG_HDR_BAND0, "&HD86224&", IG_HDR_BAND1, "&HC54F18&", IG_HDR_BAND2, "&HAD4011&", IG_HDR_BAND3}, A_SLIGHT)
    -- Bright top glossy bevel line + subtle vertical side rims
    draw_rect(ass, banner_x, banner_y, banner_w, 2, IG_HDR_HILITE, A_OPAQUE, 0)
    draw_rect(ass, banner_x, banner_y, 2, hdr_h, IG_SIDE_RIM, "&H40&", 0)
    draw_rect(ass, banner_x + banner_w - 2, banner_y, 2, hdr_h, IG_SIDE_RIM, "&H40&", 0)

    -- Dark horizontal separator rule + subtle blue highlight under it
    draw_rect(ass, banner_x, banner_y + hdr_h, banner_w, div_h, IG_DIV_DARK, A_OPAQUE, 0)

    -- ── Lower Rich Royal-Blue Body Panel ─────────────────────────────
    draw_vgradient_rect(ass, banner_x, body_y, banner_w, body_h,
                        {IG_BODY_BAND0, "&HAC3A0F&", IG_BODY_BAND1, "&H97300C&", IG_BODY_BAND2, "&H802609&", IG_BODY_BAND3}, A_BODY)
    draw_rect(ass, banner_x, body_y, banner_w, 1, IG_DIV_HILITE, "&H38&", 0)
    draw_rect(ass, banner_x, body_y, 2, body_h, IG_SIDE_RIM, "&H55&", 0)
    draw_rect(ass, banner_x + banner_w - 2, body_y, 2, body_h, IG_SIDE_RIM, "&H55&", 0)
    draw_rect(ass, banner_x, body_y + body_h - 2, banner_w, 2, IG_OUTER_DARK, A_OPAQUE, 0)

    -- ── Header Text: Left Program Title | Right "Channel | Clock" ────
    local hdr_cy   = banner_y + math.floor(hdr_h * 0.52)
    local fs_title = math.max(15, math.floor(hdr_h * 0.62))
    local fs_right = math.max(13, math.floor(hdr_h * 0.55))

    local clock_str  = get_local_clock()
    local ch_label   = get_channel_label()
    local right_text = (clock_str ~= "") and (ch_label .. " | " .. clock_str) or ch_label
    local right_est  = math.floor(#right_text * fs_right * 0.54) + math.max(16, math.floor(inner_w * 0.03))
    local title_max  = math.max(120, inner_w - right_est)
    local title_text = truncate_px(get_clean_title(), title_max, fs_title, true)

    draw_text(ass, lm, hdr_cy, 4, title_text, fs_title, C_WHITE, A_OPAQUE, true, true)
    draw_text(ass, rm, hdr_cy, 6, right_text, fs_right, C_SOFT_WHITE, A_OPAQUE, true, true)

    -- ── Body Row 1: Time Slot / Episode / Progress & Rating Box ──────
    local pos, total, remain, progress = get_playback_times()
    local fs_meta  = math.max(12, math.floor(body_h * 0.165))
    local fs_syn   = math.max(12, math.floor(body_h * 0.162))
    local row1_cy  = body_y + math.floor(body_h * 0.145)

    -- Classic white-bordered TV / Content Rating box on the right
    local rating_str = trim(meta.rating)
    local rbox_h     = math.max(22, math.floor(body_h * 0.255))
    local rbox_y     = body_y + math.max(4, math.floor(body_h * 0.055))
    local rbox_w     = 0
    if rating_str ~= "" then
        rbox_w = draw_rating_box(ass, rm, rbox_y, rbox_h, rating_str)
    end
    local rbox_pad = (rbox_w > 0) and (rbox_w + math.max(10, math.floor(pad_x * 0.55))) or 0

    -- Left metadata text (classic "5-6p" for Live TV, or episode/year/runtime for VOD)
    local left_meta = ""
    local sub_str   = trim(meta.subtitle)
    local slot_str  = trim(meta.time_slot)
    if meta.is_live then
        if slot_str ~= "" and sub_str ~= "" then
            left_meta = slot_str .. "   \194\183   " .. sub_str
        elseif slot_str ~= "" then
            left_meta = slot_str
        elseif sub_str ~= "" then
            left_meta = "LIVE   \194\183   " .. sub_str
        else
            left_meta = "LIVE"
        end
    else
        if sub_str ~= "" then
            left_meta = sub_str
        elseif slot_str ~= "" then
            left_meta = slot_str
        else
            local st = get_transport_state()
            local icon_txt = (st == "PAUSE") and "|| PAUSE"
                          or (st == "FF")    and "FF >>"
                          or (st == "REW")   and "<< REW"
                          or "> PLAY"
            left_meta = icon_txt
        end
    end

    -- Right-side elapsed / total readout for non-live On Demand (sits cleanly left of rating box)
    local time_right_str = ""
    if not meta.is_live and total > 0 then
        local st = get_transport_state()
        local prefix = (st == "PAUSE") and "PAUSED  "
                    or (st == "FF")    and "FF >>  "
                    or (st == "REW")   and "<< REW  "
                    or ""
        time_right_str = prefix .. format_time(pos) .. " / " .. format_time(total) .. " (-" .. format_time(remain) .. ")"
    end

    local time_right_w = 0
    if time_right_str ~= "" then
        local tr_x = rm - rbox_pad
        draw_text(ass, tr_x, row1_cy, 6, time_right_str, math.max(11, math.floor(fs_meta * 0.90)),
                  C_SOFT_WHITE, A_OPAQUE, true, true)
        time_right_w = math.floor(#time_right_str * fs_meta * 0.48) + 14
    end

    local left_meta_max = math.max(80, inner_w - rbox_pad - time_right_w)
    draw_text(ass, lm, row1_cy, 4, truncate_px(left_meta, left_meta_max, fs_meta, true),
              fs_meta, C_WHITE, A_OPAQUE, true, true)

    -- ── Body Row 2: 2-Line Wrapped Program Synopsis ──────────────────
    local syn_y1 = body_y + math.floor(body_h * 0.285)
    local syn_y2 = body_y + math.floor(body_h * 0.460)
    local has_sub = has_subtitle_tracks()
    local track_summary = "Audio: " .. get_audio_str() .. (has_sub and ("   |   Subtitles: " .. get_sub_str()) or "")

    local summary_text = trim(meta.summary)
    if summary_text == "" then
        -- Graceful fallback when no synopsis exists: show track details
        summary_text = track_summary
    end

    -- Reserve rating box width on line 1 if rating box reaches line 1 vertically
    local syn_w1 = inner_w - ((rbox_w > 0 and (rbox_y + rbox_h + 2) >= syn_y1) and rbox_pad or 0)
    local syn_w2 = inner_w
    local syn_lines = wrap_lines(summary_text, {syn_w1, syn_w2}, fs_syn, false)

    if syn_lines[1] then
        draw_text(ass, lm, syn_y1, 7, syn_lines[1], fs_syn, C_SOFT_WHITE, A_OPAQUE, false, true)
    end
    if syn_lines[2] then
        draw_text(ass, lm, syn_y2, 7, syn_lines[2], fs_syn, C_SOFT_WHITE, A_OPAQUE, false, true)
    end

    -- ── Body Row 3: Slim Progress Bar + Compact Interactive Controls ─
    local ctrl_div_y = body_y + math.floor(body_h * 0.655)
    draw_rect(ass, lm, ctrl_div_y, inner_w, 1, IG_DIV_DARK, "&H40&", 0)
    draw_rect(ass, lm, ctrl_div_y + 1, inner_w, 1, IG_DIV_HILITE, "&H55&", 0)

    -- Slim seek progress bar for non-live VOD (focus_row == 0 highlights it in butter-yellow)
    if not meta.is_live then
        local sbar_y = ctrl_div_y + math.max(3, math.floor(body_h * 0.032))
        local sbar_h = math.max(5, math.floor(body_h * 0.052))
        local sbar_r = math.floor(sbar_h / 2)
        local focused_bar = (focus_row == 0)
        local sbar_bc = focused_bar and IG_YELLOW_FILL or IG_SIDE_RIM
        local sbar_bw = focused_bar and 1.5 or 1

        draw_round_rect(ass, lm, sbar_y, inner_w, sbar_h, sbar_r, IG_BAR_BG, A_OPAQUE, sbar_bw, sbar_bc)
        local inset = 1
        local fill_w = math.floor((inner_w - inset * 2) * progress)
        if fill_w > 0 then
            draw_round_rect(ass, lm + inset, sbar_y + inset, fill_w, math.max(2, sbar_h - inset * 2),
                            math.max(1, math.floor((sbar_h - inset * 2) / 2)),
                            focused_bar and IG_YELLOW_FILL or IG_BAR_GREEN, A_OPAQUE, 0)
        end
        -- Crisp white playhead pip on slim bar
        local ph_x = lm + inset + fill_w
        draw_rect(ass, math.min(rm - 2, math.max(lm + 1, ph_x - 1)), sbar_y - 1, 2, sbar_h + 2, C_WHITE, A_OPAQUE, 0)
    end

    -- Compact Comcast i-Guide Pill Controls Row
    local btn_h    = math.max(18, math.floor(body_h * 0.205))
    local btn_y    = body_y + body_h - btn_h - math.max(4, math.floor(body_h * 0.042))
    local btn_r    = math.floor(btn_h / 2)
    local btn_gap  = math.max(6, math.floor(inner_w * 0.014))
    local fs_btn   = math.max(10, math.floor(btn_h * 0.56))
    local stop_w   = math.max(52, math.floor(inner_w * 0.10))
    local left_btns = build_left_btns(has_sub, has_playlist(), inner_w)
    local stop_idx  = #left_btns + 1

    local bx = lm
    for i, btn in ipairs(left_btns) do
        local sel    = (focus_row == 1 and focus_btn == i)
        local fill_c = sel and IG_YELLOW_FILL or IG_PILL_BLUE
        local bord_c = sel and C_WHITE        or IG_PILL_RIM
        local text_c = sel and C_DARK_TEXT    or C_WHITE

        draw_round_rect(ass, bx, btn_y, btn.width, btn_h, btn_r, fill_c, A_OPAQUE, 1.5, bord_c)
        draw_text(ass, bx + math.floor(btn.width / 2), btn_y + math.floor(btn_h / 2) + 1, 5,
                  btn.label, fs_btn, text_c, A_OPAQUE, true, not sel)
        bx = bx + btn.width + btn_gap
    end

    local stop_x = rm - stop_w
    -- Compact current track readout between left buttons and Stop (when room allows and summary was shown)
    local mid_space = stop_x - bx - btn_gap
    if trim(meta.summary) ~= "" and mid_space > 120 then
        local fs_trk = math.max(10, math.floor(btn_h * 0.48))
        local trk_str = truncate_px(track_summary, mid_space, fs_trk, false)
        draw_text(ass, bx + math.floor(mid_space / 2), btn_y + math.floor(btn_h / 2) + 1, 5,
                  trk_str, fs_trk, IG_MUTED, A_OPAQUE, false, true)
    end

    local stop_sel = (focus_row == 1 and focus_btn == stop_idx)
    draw_round_rect(ass, stop_x, btn_y, stop_w, btn_h, btn_r,
                    stop_sel and IG_YELLOW_FILL or IG_PILL_BLUE, A_OPAQUE, 1.5,
                    stop_sel and C_WHITE or IG_PILL_RIM)
    draw_text(ass, stop_x + math.floor(stop_w / 2), btn_y + math.floor(btn_h / 2) + 1, 5,
              "Stop", fs_btn, stop_sel and C_DARK_TEXT or C_WHITE, A_OPAQUE, true, not stop_sel)
end

-- ── OVERLAY 2: Classic Comcast DVR / On Demand Green-Bar Transport Overlay ───
local function draw_transport_bar(ass, ww, wh)
    local pos, total, _, progress = get_playback_times()
    local state = get_transport_state()

    local bar_w  = math.floor(ww * 0.88)
    local bar_x  = math.floor((ww - bar_w) / 2)
    local pad_x  = math.max(12, math.floor(bar_w * 0.022))

    local top_h  = math.max(24, math.floor(wh * 0.056))
    local mid_h  = math.max(26, math.floor(wh * 0.062))
    local tab_h  = math.max(24, math.floor(wh * 0.058))
    local total_h = top_h + mid_h + tab_h

    local top_y  = math.floor(wh * 0.945) - total_h
    local mid_y  = top_y + top_h
    local tab_y  = mid_y + mid_h

    local r_top  = math.max(4, math.floor(top_h * 0.18))
    local r_tab  = math.max(5, math.floor(tab_h * 0.24))

    -- ── Part A: Slim Dark-Teal/Navy Title Header Strip ───────────────
    draw_half_round_rect(ass, bar_x - 2, top_y - 2, bar_w + 4, top_h + mid_h + 4, r_top + 1, true,
                         TR_OUTER_DARK, "&H28&", 0)
    draw_half_round_rect(ass, bar_x, top_y, bar_w, top_h, r_top, true, TR_TEAL_BAND1, A_SLIGHT, 1, TR_OUTER_DARK)
    -- Subtle 3-band dark-teal shading inside top strip
    draw_rect(ass, bar_x + 2, top_y + 1, bar_w - 4, math.max(2, math.floor(top_h * 0.12)), TR_TEAL_RIM, "&H45&", 0)
    draw_rect(ass, bar_x + 1, top_y + math.floor(top_h * 0.14), bar_w - 2, math.floor(top_h * 0.36), TR_TEAL_BAND0, A_SLIGHT, 0)
    draw_rect(ass, bar_x + 1, top_y + math.floor(top_h * 0.50), bar_w - 2, math.ceil(top_h * 0.48), TR_TEAL_BAND2, A_SLIGHT, 0)

    local top_cy   = top_y + math.floor(top_h * 0.52)
    local fs_title = math.max(13, math.floor(top_h * 0.62))
    local badge_kind = get_source_badge()
    local badge_w = 0

    if badge_kind == "LIVE" then
        local ch_label = get_channel_label()
        local live_txt = "LIVE"
        local fs_live  = math.max(12, math.floor(top_h * 0.54))
        local dot_r    = math.max(3, math.floor(top_h * 0.16))
        local right_x  = bar_x + bar_w - pad_x
        draw_text(ass, right_x, top_cy, 6, live_txt, fs_live, C_WHITE, A_OPAQUE, true, true)
        local live_w = math.floor(#live_txt * fs_live * 0.58)
        draw_circle(ass, right_x - live_w - dot_r - 4, top_cy, dot_r, TR_LIVE_RED, A_OPAQUE)
        badge_w = live_w + dot_r * 2 + 12
        if ch_label ~= "" and ch_label:upper() ~= "LIVE TV" then
            local ch_str = ch_label .. "  "
            draw_text(ass, right_x - badge_w, top_cy, 6, ch_str, fs_live, IG_MUTED, A_OPAQUE, true, true)
            badge_w = badge_w + math.floor(#ch_str * fs_live * 0.54)
        end
    elseif badge_kind == "YT" then
        local right_x = bar_x + bar_w - pad_x
        local fs_yt   = math.max(12, math.floor(top_h * 0.54))
        local yt_w    = math.max(46, math.floor(top_h * 1.65))
        local yt_h    = math.max(14, math.floor(top_h * 0.64))
        local yt_x    = right_x - yt_w
        local yt_y    = top_cy - math.floor(yt_h / 2)
        draw_round_rect(ass, yt_x, yt_y, yt_w, yt_h, 3, C_WHITE, A_OPAQUE, 0)
        local th = math.max(6, math.floor(yt_h * 0.54))
        local tw = math.max(6, math.floor(th * 0.90))
        local tx = yt_x + math.floor(yt_w * 0.16)
        draw_triangle(ass, tx, top_cy - math.floor(th / 2), tx + tw, top_cy, tx, top_cy + math.floor(th / 2), TR_TEAL_BAND1, A_OPAQUE)
        draw_text(ass, yt_x + math.floor(yt_w * 0.68), top_cy + 1, 5, "YT", math.max(10, math.floor(fs_yt * 0.86)), TR_TEAL_BAND2, A_OPAQUE, true, false)
        badge_w = yt_w + 10
    else
        -- Classic Comcast On Demand white "ON" with tiny play triangle in the O
        badge_w = draw_on_badge(ass, bar_x + bar_w - pad_x, top_cy, top_h) + 10
    end

    local title_max = math.max(100, bar_w - pad_x * 2 - badge_w - 10)
    local title_txt = truncate_px(get_transport_title(), title_max, fs_title, false)
    draw_text(ass, bar_x + pad_x, top_cy, 4, title_txt, fs_title, C_SOFT_WHITE, A_OPAQUE, false, true)

    -- ── Part B: Middle Glossy Blue Transport Bar + Green Progress Bar ─
    draw_vgradient_rect(ass, bar_x, mid_y, bar_w, mid_h,
                        {TR_MID_BAND0, "&HC0752E&", TR_MID_BAND1, "&HA55718&", TR_MID_BAND2, "&H87410E&", TR_MID_BAND3}, A_SLIGHT)
    -- Crisp bright top highlight bevel + bottom bevel + dark outer edges
    draw_rect(ass, bar_x, mid_y, bar_w, 2, TR_MID_HILITE, "&H15&", 0)
    draw_rect(ass, bar_x, mid_y + mid_h - 2, bar_w, 2, TR_MID_BOT_RIM, "&H35&", 0)
    draw_rect(ass, bar_x, mid_y, 1, mid_h, TR_OUTER_DARK, A_OPAQUE, 0)
    draw_rect(ass, bar_x + bar_w - 1, mid_y, 1, mid_h, TR_OUTER_DARK, A_OPAQUE, 0)
    draw_rect(ass, bar_x, mid_y + mid_h, bar_w, 1, TR_OUTER_DARK, A_OPAQUE, 0)

    local mid_cy  = mid_y + math.floor(mid_h * 0.52)
    local fs_time = math.max(13, math.floor(mid_h * 0.54))

    local left_label  = meta.is_live and (trim(meta.time_slot) ~= "" and trim(meta.time_slot) or "LIVE") or "0:00"
    local right_label = meta.is_live and "LIVE" or format_transport_time(total)

    -- Reserve comfortable side slots for "0:00" and "1:37:43"
    local side_w = math.max(58, math.floor(bar_w * 0.125))
    draw_text(ass, bar_x + side_w - math.max(8, math.floor(pad_x * 0.5)), mid_cy, 6,
              left_label, fs_time, C_SOFT_WHITE, A_OPAQUE, true, true)
    draw_text(ass, bar_x + bar_w - side_w + math.max(8, math.floor(pad_x * 0.5)), mid_cy, 4,
              right_label, fs_time, C_SOFT_WHITE, A_OPAQUE, true, true)

    -- Iconic full-width Comcast Green Progress Bar
    local g_x = bar_x + side_w + math.max(4, math.floor(pad_x * 0.25))
    local g_w = bar_w - (side_w * 2) - math.max(8, math.floor(pad_x * 0.5))
    local g_h = math.max(12, math.floor(mid_h * 0.54))
    local g_y = mid_y + math.floor((mid_h - g_h) / 2)

    -- Recessed dark-green outer groove
    draw_round_rect(ass, g_x - 1, g_y - 1, g_w + 2, g_h + 2, 3, TR_GRN_GROOVE, A_OPAQUE, 0)
    -- Full glossy Comcast green track
    draw_vgradient_rect(ass, g_x, g_y, g_w, g_h, {TR_GRN_TOP, TR_GRN_MID, TR_GRN_BOT}, A_OPAQUE)

    -- Slightly brighter emerald sheen on the played portion to the left of the playhead
    local eff_progress = meta.is_live and 1.0 or progress
    local ph_rel = math.floor(g_w * eff_progress)
    if ph_rel > 2 then
        draw_vgradient_rect(ass, g_x, g_y, ph_rel, g_h, {TR_GRN_PLAY_TOP, TR_GRN_PLAY_MID, TR_GRN_PLAY_BOT}, A_OPAQUE)
    end

    -- Crisp bright white vertical playhead line (extends slightly above & below green bar)
    local ph_x = g_x + ph_rel
    local ph_w = math.max(2, math.floor(wh * 0.0042))
    local ph_ext = math.max(2, math.floor(g_h * 0.18))
    draw_rect(ass, ph_x - ph_w, g_y - ph_ext, ph_w * 3, g_h + ph_ext * 2, TR_PLAYHEAD_GLOW, A_GLOW, 0)
    draw_rect(ass, ph_x - math.floor(ph_w / 2), g_y - ph_ext, ph_w, g_h + ph_ext * 2, C_WHITE, A_OPAQUE, 0)

    -- ── Part C: Hanging Blue Transport Tab Docked Below Bar ──────────
    local tab_w    = math.max(124, math.floor(bar_w * 0.245))
    local tab_min  = bar_x + math.max(10, math.floor(pad_x * 0.85))
    local tab_max  = bar_x + bar_w - tab_w - math.max(10, math.floor(pad_x * 0.85))
    -- Track the white playhead line, anchored right under 0:00 at start like the reference
    local tab_x    = math.floor(ph_x - tab_w * 0.48)
    if tab_x < tab_min then tab_x = tab_min end
    if tab_x > tab_max then tab_x = tab_max end

    -- Outer shadow + blue tab with rounded bottom corners
    draw_half_round_rect(ass, tab_x - 2, tab_y, tab_w + 4, tab_h + 2, r_tab + 1, false, TR_OUTER_DARK, "&H30&", 0)
    draw_half_round_rect(ass, tab_x, tab_y, tab_w, tab_h, r_tab, false, TR_TAB_BAND1, A_SLIGHT, 1.5, TR_TAB_RIM)
    -- Subtle inner blue sheen bands
    local inner_tab_h = math.max(4, tab_h - 4)
    draw_rect(ass, tab_x + 2, tab_y + 1, tab_w - 4, math.floor(inner_tab_h * 0.45), TR_TAB_BAND0, "&H25&", 0)
    draw_rect(ass, tab_x + 2, tab_y + math.floor(inner_tab_h * 0.72), tab_w - 4, math.max(2, math.floor(inner_tab_h * 0.28)), TR_TAB_BAND2, "&H30&", 0)

    -- Left side of tab: current timestamp
    local tab_cy    = tab_y + math.floor(tab_h * 0.50)
    local box_w     = math.max(40, math.floor(tab_w * 0.40))
    local box_h     = math.max(16, math.floor(tab_h * 0.76))
    local box_pad_r = math.max(5, math.floor(tab_w * 0.045))
    local box_x     = tab_x + tab_w - box_w - box_pad_r
    local box_y     = tab_y + math.floor((tab_h - box_h) / 2)

    local cur_ts    = meta.is_live and "LIVE" or format_transport_time(pos)
    local ts_cx     = tab_x + math.floor((box_x - tab_x) / 2)
    draw_text(ass, ts_cx, tab_cy + 1, 5, cur_ts, fs_time, C_SOFT_WHITE, A_OPAQUE, true, true)

    -- Right side of tab: recessed dark-blue box with crisp white transport vector icon
    draw_round_rect(ass, box_x, box_y, box_w, box_h, 3, TR_BOX_BG, A_OPAQUE, 1, TR_BOX_SHADOW)
    -- Subtle inner top shadow + bright bottom rim for authentic recessed look
    draw_rect(ass, box_x + 2, box_y + 1, box_w - 4, 1, TR_BOX_SHADOW, A_OPAQUE, 0)
    draw_rect(ass, box_x + 2, box_y + box_h - 1, box_w - 4, 1, TR_BOX_HILITE, "&H30&", 0)
    draw_transport_icon(ass, box_x + math.floor(box_w / 2), box_y + math.floor(box_h / 2), box_h, state)
end

-- ── Main Draw Dispatch ───────────────────────────────────────────────────────
local function draw_osd()
    if osd_mode == "none" then
        mp.set_osd_ass(0, 0, "")
        return
    end
    local ww, wh = mp.get_osd_size()
    if ww == 0 or wh == 0 then return end

    local ass = assdraw.ass_new()
    if osd_mode == "transport" then
        draw_transport_bar(ass, ww, wh)
    else
        draw_info_banner(ass, ww, wh)
    end
    mp.set_osd_ass(ww, wh, ass.text)
end

-- ── Timers, Key Bindings, and Navigation ─────────────────────────────────────
local function flash_trick(kind)
    last_trick = kind
    if trick_timer then trick_timer:kill() end
    trick_timer = mp.add_timeout(1.2, function()
        last_trick = ""
        if osd_mode ~= "none" then draw_osd() end
    end)
end

local function unbind_osd_keys()
    if not keys_bound then return end
    keys_bound = false
    mp.remove_key_binding("osd-up")
    mp.remove_key_binding("osd-down")
    mp.remove_key_binding("osd-left")
    mp.remove_key_binding("osd-right")
    mp.remove_key_binding("osd-enter")
    mp.remove_key_binding("osd-space")
    mp.remove_key_binding("osd-esc")
    mp.remove_key_binding("osd-bs")
    mp.remove_key_binding("osd-info")
end

local function hide_osd()
    osd_mode = "none"
    mp.set_osd_ass(0, 0, "")
    if update_timer then update_timer:stop(); update_timer = nil end
    if idle_timer   then idle_timer:kill();   idle_timer   = nil end
    unbind_osd_keys()
end

local function reset_idle_timer(custom_timeout)
    if idle_timer then idle_timer:kill() end
    local timeout = custom_timeout
    if not timeout then
        if osd_mode == "transport" then
            timeout = mp.get_property_bool("pause", false) and PAUSED_TIMEOUT or TRANSPORT_TIMEOUT
        else
            timeout = INFO_TIMEOUT
        end
    end
    idle_timer = mp.add_timeout(timeout, function()
        if osd_mode ~= "none" then
            hide_osd()
        end
    end)
end

local function info_button_count()
    local ww, wh = mp.get_osd_size()
    local inner_w = math.max(300, math.floor(ww * 0.935 * 0.94))
    return #build_left_btns(has_subtitle_tracks(), has_playlist(), inner_w) + 1
end

local function handle_osd_key(action)
    if osd_mode == "transport" then
        if action == "up" or action == "down" or action == "info" then
            -- Smoothly transition from green scrubbing bar to full i-Guide Info Banner
            osd_mode = "info"
            focus_row = 1
            reset_idle_timer(INFO_TIMEOUT)
            draw_osd()
            return
        elseif action == "left" then
            flash_trick("REW")
            mp.command("no-osd seek -" .. SEEK_SECONDS)
            reset_idle_timer(TRANSPORT_TIMEOUT)
            draw_osd()
            return
        elseif action == "right" then
            flash_trick("FF")
            mp.command("no-osd seek " .. SEEK_SECONDS)
            reset_idle_timer(TRANSPORT_TIMEOUT)
            draw_osd()
            return
        elseif action == "enter" or action == "space" then
            last_trick = ""
            mp.command("no-osd cycle pause")
            reset_idle_timer()
            draw_osd()
            return
        elseif action == "esc" then
            hide_osd()
            return
        end
    elseif osd_mode == "info" then
        reset_idle_timer(INFO_TIMEOUT)
        if action == "up" then
            focus_row = meta.is_live and 1 or 0
        elseif action == "down" then
            focus_row = 1
        elseif action == "left" then
            if focus_row == 0 and not meta.is_live then
                flash_trick("REW")
                mp.command("no-osd seek -" .. SEEK_SECONDS)
            else
                local total_btns = info_button_count()
                focus_btn = focus_btn > 1 and (focus_btn - 1) or total_btns
            end
        elseif action == "right" then
            if focus_row == 0 and not meta.is_live then
                flash_trick("FF")
                mp.command("no-osd seek " .. SEEK_SECONDS)
            else
                local total_btns = info_button_count()
                focus_btn = focus_btn < total_btns and (focus_btn + 1) or 1
            end
        elseif action == "enter" then
            if focus_row == 1 then
                local ww = mp.get_osd_size()
                local inner_w = math.max(300, math.floor(ww * 0.935 * 0.94))
                local btns = build_left_btns(has_subtitle_tracks(), has_playlist(), inner_w)
                local clamped = math.min(focus_btn, #btns + 1)
                if clamped <= #btns then
                    btns[clamped].action()
                else
                    btn_actions[4]() -- Stop
                end
            else
                last_trick = ""
                mp.command("no-osd cycle pause")
            end
        elseif action == "space" then
            last_trick = ""
            mp.command("no-osd cycle pause")
        elseif action == "info" or action == "esc" then
            hide_osd()
            return
        end
        draw_osd()
    end
end

local function bind_osd_keys()
    if keys_bound then return end
    keys_bound = true
    mp.add_forced_key_binding("UP",    "osd-up",    function() handle_osd_key("up")    end)
    mp.add_forced_key_binding("DOWN",  "osd-down",  function() handle_osd_key("down")  end)
    mp.add_forced_key_binding("LEFT",  "osd-left",  function() handle_osd_key("left")  end, {repeatable = true})
    mp.add_forced_key_binding("RIGHT", "osd-right", function() handle_osd_key("right") end, {repeatable = true})
    mp.add_forced_key_binding("ENTER", "osd-enter", function() handle_osd_key("enter") end)
    mp.add_forced_key_binding("SPACE", "osd-space", function() handle_osd_key("space") end)
    mp.add_forced_key_binding("ESC",   "osd-esc",   function() handle_osd_key("esc")   end)
    mp.add_forced_key_binding("BS",    "osd-bs",    function() handle_osd_key("esc")   end)
    mp.add_forced_key_binding("i",     "osd-info",  function() handle_osd_key("info")  end)
end

local function show_osd(mode, timeout_override)
    mp.commandv("script-message", "240mp-osd-volume-hide")
    osd_mode = mode
    if mode == "info" then
        focus_row = 1
    end
    bind_osd_keys()
    draw_osd()
    if not update_timer then
        update_timer = mp.add_periodic_timer(0.25, draw_osd)
    end
    reset_idle_timer(timeout_override)
end

-- ── Script Messages (IPC & Inter-Script Coordination) ────────────────────────
mp.register_script_message("240mp-osd-menu-hide", function()
    if osd_mode ~= "none" then hide_osd() end
end)

mp.register_script_message("240mp-osd-menu-show", function()
    show_osd("info", INFO_TIMEOUT)
end)

mp.register_script_message("240mp-osd-transport-show", function(trick)
    if trick == "FF" or trick == "REW" then
        flash_trick(trick)
    elseif trick == "PLAY" or trick == "PAUSE" or trick == "TOGGLE" then
        last_trick = ""
    end
    show_osd("transport")
end)

mp.register_script_message("240mp-osd-meta", function(json_str)
    if not json_str or json_str == "" then return end
    local parsed = mp_utils.parse_json(json_str)
    if type(parsed) == "table" then
        apply_meta_table(parsed)
        if osd_mode ~= "none" then draw_osd() end
    end
end)

mp.register_script_message("skip-overlay-state", function(state)
    skip_active = (state == "1")
    if skip_active then focus_btn = 1 end
    if osd_mode == "info" then draw_osd() end
end)

-- ── Idle / Default Key Bindings (when OSD is hidden) ─────────────────────────
mp.add_forced_key_binding("UP",   "open_info_up",   function() show_osd("info", INFO_TIMEOUT) end)
mp.add_forced_key_binding("DOWN", "open_info_down", function() show_osd("info", INFO_TIMEOUT) end)
mp.add_forced_key_binding("i",    "open_info_i",    function() show_osd("info", INFO_TIMEOUT) end)
mp.add_forced_key_binding("MENU", "open_info_menu", function() show_osd("info", INFO_TIMEOUT) end)

-- Scrubbing / transport keys open the classic Comcast green-bar transport overlay
mp.add_forced_key_binding("LEFT", "open_transport_left", function()
    flash_trick("REW")
    mp.command("no-osd seek -" .. SEEK_SECONDS)
    show_osd("transport", TRANSPORT_TIMEOUT)
end, {repeatable = true})

mp.add_forced_key_binding("RIGHT", "open_transport_right", function()
    flash_trick("FF")
    mp.command("no-osd seek " .. SEEK_SECONDS)
    show_osd("transport", TRANSPORT_TIMEOUT)
end, {repeatable = true})

mp.add_forced_key_binding("SPACE", "open_transport_space", function()
    last_trick = ""
    mp.command("no-osd cycle pause")
    show_osd("transport")
end)

mp.add_forced_key_binding("ENTER", "open_transport_enter", function()
    last_trick = ""
    mp.command("no-osd cycle pause")
    show_osd("transport")
end)

mp.add_key_binding("ESC", "bg-esc", function() mp.command("quit") end)
mp.add_key_binding("BS",  "bg-bs",  function() mp.command("quit") end)

-- Redraw promptly when pause state changes (e.g. via external IPC or HID media key)
mp.observe_property("pause", "bool", function()
    if osd_mode ~= "none" then draw_osd() end
end)

-- Brief classic Comcast i-Guide info banner on stream start / channel tune
mp.register_event("file-loaded", function()
    local preview_mode = mp.get_opt("osc-preview-mode")
    if preview_mode == "info" then
        show_osd("info", 60)
        return
    elseif preview_mode == "transport" then
        local pt = mp.get_opt("osc-preview-trick")
        if pt == "FF" or pt == "REW" then last_trick = pt end
        show_osd("transport", 60)
        return
    end
    if not no_startup_osd then
        show_osd("info", STARTUP_TIMEOUT)
    end
end)
