-- Classic Comcast i-Guide & DVR/On Demand Playback Overlays for 240-MP
--
-- Implements 1:1 replicas of the classic Motorola DCT / Comcast cable-box OSDs:
--   1. Classic Comcast i-Guide Royal-Blue Lower-Third Info Banner ("info" mode)
--      Full-width edge-to-edge electric royal-blue lower-third banner with glossy
--      top header (Title on left, "Channel | Clock" on right), recessed cobalt
--      seam, bright electric-blue body with time slot/subtitle, solid white
--      rounded-square TV/MPAA rating badge with blue bold lettering, and 2 large
--      full-width lines of condensed synopsis — zero media-player chrome.
--   2. Classic Comcast DVR / On Demand Green-Bar Scrubber ("transport" mode)
--      Soft translucent ocean-teal title strip with iconic white ON play-in-O
--      (or LIVE / YT) badge, glossy steel-cerulean transport bar with 0:00 ..
--      runtime and chunky emerald-green track + tall white playhead needle, plus
--      hanging bottom-lit blue transport tab with timestamp and recessed teal
--      Play / Pause / FF / REW vector icon box.
--   3. On-Demand Track & Playback Controls Drawer ("controls" mode, DOWN / m)
--      Separate interactive controls bar preserving all 240-MP controls:
--      Skip Intro/Credits, Audio, Subtitles, Crop, Playlist Prev/Next, Stop.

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
local osd_mode      = "none" -- "none" | "info" | "transport" | "controls"
local focus_row     = 1      -- 0: Seek Bar, 1: Interactive Buttons (in "controls" mode)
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
local CONTROLS_TIMEOUT   = 5.5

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

-- ── Exact Sampled Color Palettes in ASS BGR (&HBBGGRR&) format ───────────────
local C_WHITE          = "&HFFFFFF&"
local C_IG_TEXT        = "&HFFF5EE&" -- #EEF5FF crisp CRT cable white
local C_IG_SHADOW      = "&H3A0C04&" -- #040C3A soft dark-cobalt shadow
local C_TR_TEXT        = "&HF4EFE4&" -- #E4EFF4 slightly cool off-white
local C_TR_SHADOW      = "&H221306&" -- #061322 soft dark-teal shadow
local C_DARK_TEXT      = "&H1C1511&" -- #11151C

-- Overlay 1: Exact sampled electric royal-blue stops from i-Guide reference
local IG_TOP_EDGE      = "&HFF9458&" -- #5894FF crisp glossy top highlight
local IG_HDR_BANDS     = {
    "&HF76D32&", -- #326DF7
    "&HF65D28&", -- #285DF6
    "&HF45222&", -- #2252F4
    "&HEB441C&", -- #1C44EB
    "&HE83A16&", -- #163AE8
    "&HDE3312&", -- #1233DE
    "&HD43011&", -- #1130D4
    "&HC8240B&", -- #0B24C8
    "&HBD220A&", -- #0A22BD
    "&HB01B07&", -- #071BB0
}
local IG_SEAM_TOP      = "&H881607&" -- #071688
local IG_SEAM_MID      = "&H721205&" -- #051272 recessed cobalt seam
local IG_SEAM_BOT      = "&HA8250D&" -- #0D25A8
local IG_BODY_BANDS    = {
    "&HD23A15&", -- #153AD2
    "&HE23715&", -- #1537E2
    "&HE63816&", -- #1638E6
    "&HE93915&", -- #1539E9 bright electric royal blue body
    "&HE83715&", -- #1537E8
    "&HE03513&", -- #1335E0
    "&HDA3212&", -- #1232DA
    "&HD53011&", -- #1130D5 stays bright cobalt to bottom
}
local IG_BOT_EDGE0     = "&H8A1B08&" -- #081B8A thin soft dark-blue bottom bevel
local IG_BOT_EDGE1     = "&H480D03&" -- #030D48 bottom anchor

-- Solid white rounded-square TV/Content rating badge with electric-blue text
local IG_BADGE_FILL    = "&HFFF1E4&" -- #E4F1FF crisp white/pale-ice square
local IG_BADGE_TEXT    = "&H9E240B&" -- #0B249E bold royal-blue stacked letters
local IG_BADGE_SHADOW  = "&H781A07&" -- #071A78 subtle dark-blue drop shadow

-- Controls Drawer accent colors
local CT_PILL_BLUE     = "&HBF4518&" -- #1845BF
local CT_PILL_RIM      = "&HF8CC9E&" -- #9ECCF8
local CT_YELLOW_FILL   = "&H86ECF8&" -- #F8EC86
local CT_MUTED         = "&HFFE4CE&" -- #CEE4FF
local CT_BAR_BG        = "&H7C1E08&" -- #081E7C
local CT_BAR_GREEN     = "&H448228&" -- #288244

-- Overlay 2: Exact sampled ocean-teal, steel-cerulean & emerald-green stops
local TR_TEAL_RIM      = "&H7C6632&" -- #32667C soft glowing top rim
local TR_TEAL_BANDS    = {
    "&H58421E&", -- #1E4258
    "&H5B431B&", -- #1B435B
    "&H5E441A&", -- #1A445E
    "&H5A4119&", -- #19415A
    "&H5E441B&", -- #1B445E
}
local TR_TEAL_SEAM     = "&H725628&" -- #285672 soft blend into middle bar

local TR_MID_BANDS     = {
    "&H9C7848&", -- #48789C glossy steel-cerulean top sheen
    "&H967242&", -- #427296
    "&H926D3D&", -- #3D6D92
    "&H8F6737&", -- #37678F
    "&H8C6131&", -- #31618C
    "&H845628&", -- #285684
    "&H7E4D21&", -- #214D7E
    "&H74441A&", -- #1A4474
    "&H623613&", -- #133662
    "&H4A260C&", -- #0C264A soft darkened bottom edge
}
local TR_MID_BOT_SOFT  = "&H3A1E08&" -- #081E3A

local TR_GRN_EDGE      = "&H3C4C1D&" -- #1D4C3C subtle soft groove (no black)
local TR_GRN_BANDS     = {
    "&H4D6D2F&", -- #2F6D4D top blend
    "&H427130&", -- #307142
    "&H407331&", -- #317340 exact Comcast emerald-green body
    "&H427131&", -- #317142
    "&H466F30&", -- #306F46
    "&H465724&", -- #245746 soft bottom shade
}
local TR_GRN_PLAY_BANDS = {
    "&H547E35&", -- #357E54 subtly brighter played portion
    "&H4A8537&", -- #37854A
    "&H488838&", -- #388848
    "&H4A8437&", -- #37844A
    "&H4D7E35&", -- #357E4D
    "&H4A672A&", -- #2A674A
}
local TR_PLAYHEAD_GLOW = "&HCFF5C0&" -- #C0F5CF subtle luminous white-green halo
local TR_PLAYHEAD_CORE = "&HF4FFF2&" -- #F2FFF4 bright white needle

-- Hanging tab: inverted gradient (darker under main bar -> bright bottom lip)
local TR_TAB_BANDS     = {
    "&H673915&", -- #153967 tucked under main bar shadow
    "&H6C4219&", -- #19426C
    "&H764C21&", -- #214C76
    "&H7D5429&", -- #29547D
    "&H875E33&", -- #335E87
    "&H91673C&", -- #3C6791
    "&H9A7146&", -- #46719A
    "&H9E7B54&", -- #547B9E bright glossy bottom lip
}
local TR_TAB_BOT_SOFT  = "&H4B3016&" -- #16304B
local TR_BOX_FILL      = "&H60441B&" -- #1B4460 recessed teal play-icon box
local TR_BOX_IN_DARK   = "&H4C3312&" -- #12334C subtle top/left recess
local TR_BOX_IN_LIGHT  = "&H92764D&" -- #4D7692 subtle bottom/right highlight
local TR_LIVE_RED      = "&H2B2BE6&" -- #E62B2B

local A_OPAQUE         = "&H00&"
local A_IG_HDR         = "&H04&" -- ~98% opaque solid cable broadcast blue
local A_IG_BODY        = "&H06&" -- ~97% opaque solid cable broadcast blue
local A_TR_TEAL        = "&H12&" -- ~93% soft translucent dark ocean teal
local A_TR_MID         = "&H0C&" -- ~95% glossy cerulean bar
local A_TR_TAB         = "&H0E&" -- ~94% hanging tab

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

    if s:match("^https?://") or s:match("^rtsp://") or s:match("^rtmp://") then
        s = s:gsub("%?.*$", "")
        s = s:match("([^/]+)$") or ""
    elseif s:find("?", 1, true) and (
        s:find("X%-Plex%-") or s:find("x%-plex%-") or
        s:find("ApiKey=")   or s:find("api_key=") or s:find("token=")
    ) then
        s = trim(s:gsub("%?.*$", ""))
    end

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

local function get_transport_title()
    local base = get_clean_title()
    local sub  = trim(meta.subtitle)
    if sub ~= "" and sub:match("^S%d+E%d+") then
        return base .. " — " .. sub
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

local function truncate_px(text, max_px, fs, char_ratio)
    local s = trim(text)
    if s == "" then return "" end
    local char_w = fs * (char_ratio or 0.44)
    local max_chars = math.max(4, math.floor(max_px / char_w))
    if #s <= max_chars then return s end
    if max_chars <= 3 then return s:sub(1, max_chars) end
    return trim(s:sub(1, max_chars - 3)) .. "..."
end

local function wrap_lines(text, line_widths, fs, char_ratio)
    local s = trim(text):gsub("[\r\n\t]+", " "):gsub("%s+", " ")
    if s == "" then return {} end

    local char_w = fs * (char_ratio or 0.41)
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
                    cur = w:sub(1, math.max(1, max_chars - 3)) .. "..."
                    idx = idx + 1
                end
                break
            end
        end

        if line_no == max_lines and idx <= #words then
            if #cur + 3 <= max_chars then
                cur = cur .. "..."
            else
                local cut = cur:sub(1, math.max(1, max_chars - 3))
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
            width = math.max(58, math.floor(bar_w * 0.105)),
            action = function() mp.commandv("script-message", "skip-segment") end
        }
    end
    btns[#btns + 1] = {label = "Audio", width = math.max(62, math.floor(bar_w * 0.115)), action = btn_actions[1]}
    if has_sub then
        btns[#btns + 1] = {label = "Subtitles", width = math.max(82, math.floor(bar_w * 0.15)), action = btn_actions[2]}
    end
    if not hide_crop then
        btns[#btns + 1] = {label = "Crop", width = math.max(56, math.floor(bar_w * 0.10)), action = btn_actions[3]}
    end
    if has_pl then
        btns[#btns + 1] = {label = "<", width = math.max(32, math.floor(bar_w * 0.055)), action = btn_actions[5]}
        btns[#btns + 1] = {label = ">", width = math.max(32, math.floor(bar_w * 0.055)), action = btn_actions[6]}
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
local function draw_rect(ass, x, y, w, h, fc, fa, bs, bc, ba)
    if w <= 0 or h <= 0 then return end
    ass:new_event()
    ass:pos(x, y)
    if bs and bs > 0 then
        ass:append(string.format("{\\bord%g\\3c%s\\3a%s\\1c%s\\1a%s\\shad0}",
            bs, bc or fc, ba or "&H00&", fc, fa))
    else
        ass:append(string.format("{\\bord0\\1c%s\\1a%s\\shad0}", fc, fa))
    end
    ass:draw_start()
    ass:rect_cw(0, 0, w, h)
    ass:draw_stop()
end

local function draw_round_rect(ass, x, y, w, h, r, fc, fa, bs, bc, ba)
    if w <= 0 or h <= 0 then return end
    r = math.min(r, math.floor(w / 2), math.floor(h / 2))
    ass:new_event()
    ass:pos(x, y)
    if bs and bs > 0 then
        ass:append(string.format("{\\bord%g\\3c%s\\3a%s\\1c%s\\1a%s\\shad0}",
            bs, bc or fc, ba or "&H00&", fc, fa))
    else
        ass:append(string.format("{\\bord0\\1c%s\\1a%s\\shad0}", fc, fa))
    end
    ass:draw_start()
    ass:round_rect_cw(0, 0, w, h, r)
    ass:draw_stop()
end

local function draw_half_round_rect(ass, x, y, w, h, r, round_top, fc, fa, bs, bc, ba)
    if w <= 0 or h <= 0 then return end
    r = math.min(r, math.floor(w / 2), math.floor(h / 2))
    local c = math.floor(r * 0.5523)
    ass:new_event()
    ass:pos(x, y)
    if bs and bs > 0 then
        ass:append(string.format("{\\bord%g\\3c%s\\3a%s\\1c%s\\1a%s\\shad0}",
            bs, bc or fc, ba or "&H00&", fc, fa))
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

-- Vertical banded gradient fill clipped cleanly to a rectangle
local function draw_vgradient_rect(ass, x, y, w, h, bands, fa)
    local n = #bands
    if n == 0 or w <= 0 or h <= 0 then return end
    local cur_y = y
    for i = 1, n do
        local next_y = (i == n) and (y + h) or (y + math.floor(h * i / n))
        local bh = next_y - cur_y
        if bh > 0 then
            draw_rect(ass, x, cur_y, w, bh, bands[i], fa, 0)
        end
        cur_y = next_y
    end
end

-- Vertical gradient clipped cleanly inside a half-rounded rectangle (1px-smooth corner curves)
local function draw_vgradient_half_round(ass, x, y, w, h, r, round_top, bands, fa)
    local n = #bands
    if n == 0 or w <= 0 or h <= 0 then return end
    r = math.min(r, math.floor(w / 2), math.floor(h / 2))

    local function band_for_y(rel_y)
        local idx = math.floor(rel_y * n / h) + 1
        if idx < 1 then idx = 1 end
        if idx > n then idx = n end
        return bands[idx]
    end

    if round_top then
        -- 1px scanlines for silky-smooth rounded top corners
        for dy = 0, r - 1 do
            local cy = r - (dy + 0.5)
            local inset = math.max(0, math.floor(r - math.sqrt(math.max(0, r * r - cy * cy)) + 0.5))
            draw_rect(ass, x + inset, y + dy, w - inset * 2, 1, band_for_y(dy), fa, 0)
        end
        -- Full-width gradient bands below the corner radius
        local cur_y = y + r
        for i = 1, n do
            local next_y = (i == n) and (y + h) or (y + math.floor(h * i / n))
            if next_y > cur_y then
                draw_rect(ass, x, cur_y, w, next_y - cur_y, bands[i], fa, 0)
                cur_y = next_y
            end
        end
    else
        -- Full-width gradient bands above the bottom corner radius
        local body_end = y + h - r
        local cur_y = y
        for i = 1, n do
            local next_y = math.min(body_end, (i == n) and body_end or (y + math.floor(h * i / n)))
            if next_y > cur_y then
                draw_rect(ass, x, cur_y, w, next_y - cur_y, bands[i], fa, 0)
                cur_y = next_y
            end
        end
        if cur_y < body_end then
            draw_rect(ass, x, cur_y, w, body_end - cur_y, bands[n], fa, 0)
        end
        -- 1px scanlines for silky-smooth rounded bottom corners
        for dy = 0, r - 1 do
            local rel_y = (h - r) + dy
            local cy = (dy + 0.5)
            local inset = math.max(0, math.floor(r - math.sqrt(math.max(0, r * r - cy * cy)) + 0.5))
            draw_rect(ass, x + inset, y + rel_y, w - inset * 2, 1, band_for_y(rel_y), fa, 0)
        end
    end
end

-- Styled ASS text with font family, condensation (\fscx), and soft drop shadow (ZERO cartoon \bord)
local function draw_text(ass, x, y, anchor, text, fs, fc, fa, opts)
    if not text or text == "" then return end
    opts = opts or {}
    local font  = opts.font   or "Liberation Sans"
    local bold  = (opts.bold ~= false) and "\\b1" or "\\b0"
    local fscx  = opts.fscx   and string.format("\\fscx%d", opts.fscx) or ""
    local sh_d  = opts.shad   or 0
    local blur  = opts.blur   and string.format("\\blur%g", opts.blur) or ""
    local sh_c  = opts.shad_c or C_IG_SHADOW
    local sh_a  = opts.shad_a or "&H28&"
    local sh    = (sh_d > 0) and string.format("\\shad%g\\4c%s\\4a%s%s", sh_d, sh_c, sh_a, blur) or "\\shad0"
    ass:new_event()
    ass:append(string.format(
        "{\\an%d\\pos(%d,%d)\\fn%s%s%s\\fs%d\\1c%s\\1a%s%s\\bord0}%s",
        anchor, x, y, font, bold, fscx, fs, fc, fa, sh, ass_escape(text)))
end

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

-- Exact Comcast solid white rounded-square TV / Content Rating Badge with bold royal-blue text
local function draw_iguide_rating_badge(ass, right_x, top_y, box_h, rating_raw)
    local r = trim(rating_raw):upper()
    if r == "" then return 0 end

    local tv_sub = r:match("^TV[%-%s]*(.+)$")
    local is_tv  = (tv_sub ~= nil and tv_sub ~= "")
    local box_w  = math.floor(box_h * 1.06)
    if not is_tv and #r >= 4 then
        box_w = math.floor(box_h * 1.60)
    elseif not is_tv and #r >= 2 then
        box_w = math.floor(box_h * 1.28)
    elseif is_tv and #tv_sub >= 3 then
        box_w = math.floor(box_h * 1.20)
    end

    local bx = right_x - box_w
    local rad = math.max(3, math.floor(box_h * 0.18))

    -- Soft dark-blue shadow behind the solid white badge (matches ref1_tvg_crop.png)
    draw_round_rect(ass, bx + 2, top_y + 2, box_w, box_h, rad, IG_BADGE_SHADOW, "&H45&", 0)
    -- Solid crisp white/pale-ice rounded square
    draw_round_rect(ass, bx, top_y, box_w, box_h, rad, IG_BADGE_FILL, A_OPAQUE, 0)

    local cx = bx + math.floor(box_w / 2)
    if is_tv then
        local fs_tv  = math.max(10, math.floor(box_h * 0.56))
        local fs_val = math.max(12, math.floor(box_h * 0.72))
        draw_text(ass, cx, top_y + math.floor(box_h * 0.27), 5, "TV", fs_tv, IG_BADGE_TEXT, A_OPAQUE,
                  {font = "Liberation Sans", bold = true, fscx = 94, shad = 0})
        draw_text(ass, cx, top_y + math.floor(box_h * 0.72), 5, tv_sub, fs_val, IG_BADGE_TEXT, A_OPAQUE,
                  {font = "Liberation Sans", bold = true, fscx = 98, shad = 0})
    else
        local fs_mpaa = math.max(12, math.floor(box_h * (#r >= 4 and 0.50 or 0.68)))
        draw_text(ass, cx, top_y + math.floor(box_h * 0.52), 5, r, fs_mpaa, IG_BADGE_TEXT, A_OPAQUE,
                  {font = "Liberation Sans", bold = true, fscx = 92, shad = 0})
    end

    return box_w
end

-- Exact Comcast "ON" logo badge (compact thick white O with cutout play triangle + bold white N)
local function draw_on_badge(ass, right_x, cy, strip_h)
    local fs_n = math.max(14, math.floor(strip_h * 0.76))
    local r    = math.max(5, math.floor(fs_n * 0.365))
    local n_w  = math.floor(fs_n * 0.62)
    local o_cx = right_x - n_w - r

    -- Soft dark-teal shadow behind white O
    draw_circle(ass, o_cx + 1, cy + 1, r, C_TR_SHADOW, "&H45&")
    draw_circle(ass, o_cx, cy, r, C_WHITE, A_OPAQUE)

    -- Cutout play triangle centered inside O
    local tw = math.max(4, math.floor(r * 0.85))
    local th = math.max(4, math.floor(r * 0.96))
    local tx = o_cx - math.floor(tw * 0.34)
    draw_triangle(ass,
                  tx, cy - math.floor(th / 2),
                  tx + tw, cy,
                  tx, cy + math.floor(th / 2),
                  TR_TEAL_BANDS[3], A_OPAQUE)

    -- Bold white N tightly kerned against the O
    draw_text(ass, o_cx + r, cy + 1, 4, "N", fs_n, C_WHITE, A_OPAQUE,
              {font = "Liberation Sans", bold = true, fscx = 96, shad = 1.2, blur = 0.8, shad_c = C_TR_SHADOW})
    return (r * 2) + n_w + 4
end

-- Transport icon (Play / Pause / FF / REW) inside recessed teal box
local function draw_transport_icon(ass, cx, cy, ih, state)
    local half_h = math.max(5, math.floor(ih * 0.34))
    if state == "PAUSE" then
        local bar_w = math.max(3, math.floor(ih * 0.16))
        local gap   = math.max(3, math.floor(ih * 0.18))
        local x1 = math.floor(cx - gap / 2 - bar_w)
        local x2 = math.floor(cx + gap / 2)
        draw_rect(ass, x1 + 2, cy - half_h + 2, bar_w, half_h * 2, C_TR_SHADOW, "&H40&", 0)
        draw_rect(ass, x2 + 2, cy - half_h + 2, bar_w, half_h * 2, C_TR_SHADOW, "&H40&", 0)
        draw_rect(ass, x1, cy - half_h, bar_w, half_h * 2, C_WHITE, A_OPAQUE, 0)
        draw_rect(ass, x2, cy - half_h, bar_w, half_h * 2, C_WHITE, A_OPAQUE, 0)
    elseif state == "FF" then
        local tw = math.max(6, math.floor(ih * 0.34))
        local t1x = cx - tw
        local t2x = cx
        draw_triangle(ass, t1x + 2, cy - half_h + 2, t1x + tw + 2, cy + 2, t1x + 2, cy + half_h + 2, C_TR_SHADOW, "&H40&")
        draw_triangle(ass, t2x + 2, cy - half_h + 2, t2x + tw + 2, cy + 2, t2x + 2, cy + half_h + 2, C_TR_SHADOW, "&H40&")
        draw_triangle(ass, t1x, cy - half_h, t1x + tw, cy, t1x, cy + half_h, C_WHITE, A_OPAQUE)
        draw_triangle(ass, t2x, cy - half_h, t2x + tw, cy, t2x, cy + half_h, C_WHITE, A_OPAQUE)
    elseif state == "REW" then
        local tw = math.max(6, math.floor(ih * 0.34))
        local t1x = cx
        local t2x = cx + tw
        draw_triangle(ass, t1x + 2, cy - half_h + 2, t1x - tw + 2, cy + 2, t1x + 2, cy + half_h + 2, C_TR_SHADOW, "&H40&")
        draw_triangle(ass, t2x + 2, cy - half_h + 2, t2x - tw + 2, cy + 2, t2x + 2, cy + half_h + 2, C_TR_SHADOW, "&H40&")
        draw_triangle(ass, t1x, cy - half_h, t1x - tw, cy, t1x, cy + half_h, C_WHITE, A_OPAQUE)
        draw_triangle(ass, t2x, cy - half_h, t2x - tw, cy, t2x, cy + half_h, C_WHITE, A_OPAQUE)
    else
        -- Crisp white Play triangle matching ref2_left_crop.png
        local tw = math.max(7, math.floor(ih * 0.44))
        local lx = cx - math.floor(tw * 0.42)
        draw_triangle(ass, lx + 2, cy - half_h + 2, lx + tw + 2, cy + 2, lx + 2, cy + half_h + 2, C_TR_SHADOW, "&H40&")
        draw_triangle(ass, lx, cy - half_h, lx + tw, cy, lx, cy + half_h, C_WHITE, A_OPAQUE)
    end
end

-- ── OVERLAY 1: Pure 1:1 Classic Comcast i-Guide Royal-Blue Info Banner ───────
-- Flush edge-to-edge full width, anchored flush at bottom, ZERO extra buttons or
-- track footers — identical to Motorola DCT / Comcast i-Guide lower-third.
local function draw_info_banner(ass, ww, wh)
    -- Full-width edge-to-edge, ~26% of frame height anchored flush to bottom
    local banner_h = math.floor(wh * 0.262)
    local banner_y = wh - banner_h
    local hdr_h    = math.floor(banner_h * 0.285)
    local seam_h   = math.max(3, math.floor(banner_h * 0.024))
    local body_y   = banner_y + hdr_h + seam_h
    local body_h   = banner_h - hdr_h - seam_h

    -- Text safe horizontal margins (~5.8% of width, matching reference overscan padding)
    local pad_x    = math.floor(ww * 0.058)
    local lm       = pad_x
    local rm       = ww - pad_x
    local inner_w  = rm - lm

    -- ── Top Electric Royal-Blue Header Bar ───────────────────────────
    draw_vgradient_rect(ass, 0, banner_y, ww, hdr_h, IG_HDR_BANDS, A_IG_HDR)
    -- Crisp bright top sheen highlight line (no black box outline!)
    draw_rect(ass, 0, banner_y, ww, math.max(2, math.floor(wh * 0.004)), IG_TOP_EDGE, "&H22&", 0)

    -- ── Recessed Dark-Cobalt Horizontal Seam ─────────────────────────
    local s1 = math.max(1, math.floor(seam_h / 3))
    draw_rect(ass, 0, banner_y + hdr_h, ww, s1, IG_SEAM_TOP, A_IG_HDR, 0)
    draw_rect(ass, 0, banner_y + hdr_h + s1, ww, seam_h - s1 * 2 + 1, IG_SEAM_MID, A_OPAQUE, 0)
    draw_rect(ass, 0, body_y - 1, ww, 1, IG_SEAM_BOT, A_IG_BODY, 0)

    -- ── Lower Electric Royal-Blue Body Panel ─────────────────────────
    draw_vgradient_rect(ass, 0, body_y, ww, body_h, IG_BODY_BANDS, A_IG_BODY)
    -- Thin soft dark-blue bottom edge flush to bottom of frame
    local bot_e = math.max(3, math.floor(wh * 0.008))
    draw_rect(ass, 0, wh - bot_e, ww, math.ceil(bot_e * 0.55), IG_BOT_EDGE0, A_OPAQUE, 0)
    draw_rect(ass, 0, wh - math.floor(bot_e * 0.45), ww, math.floor(bot_e * 0.45), IG_BOT_EDGE1, A_OPAQUE, 0)

    -- ── Header Text: Bold Condensed Title | "Channel | Clock" ────────
    local hdr_cy   = banner_y + math.floor(hdr_h * 0.52)
    local fs_title = math.max(21, math.floor(banner_h * 0.250))
    local fs_right = math.max(19, math.floor(banner_h * 0.228))
    local txt_opts = {
        font   = "Liberation Sans Narrow",
        bold   = true,
        fscx   = 96,
        shad   = math.max(1.5, math.floor(wh * 0.0032)),
        blur   = 1.1,
        shad_c = C_IG_SHADOW,
        shad_a = "&H24&",
    }

    local clock_str  = get_local_clock()
    local ch_label   = get_channel_label()
    local right_text = (clock_str ~= "") and (ch_label .. " | " .. clock_str) or ch_label
    local right_est  = math.floor(#right_text * fs_right * 0.43) + math.floor(ww * 0.03)
    local title_max  = math.max(140, inner_w - right_est)
    local title_text = truncate_px(get_clean_title(), title_max, fs_title, 0.43)

    draw_text(ass, lm, hdr_cy, 4, title_text, fs_title, C_IG_TEXT, A_OPAQUE, txt_opts)
    draw_text(ass, rm, hdr_cy, 6, right_text, fs_right, C_IG_TEXT, A_OPAQUE, txt_opts)

    -- ── Body Row 1: Time Slot / Subtitle (left) & Solid White Rating Badge (right) ─
    local pos, total, _, _ = get_playback_times()
    local fs_slot  = math.max(18, math.floor(banner_h * 0.205))
    local fs_syn   = math.max(19, math.floor(banner_h * 0.215))
    local row1_cy  = body_y + math.floor(body_h * 0.160)

    local rating_str = trim(meta.rating)
    local badge_h    = math.max(22, math.floor(body_h * 0.275))
    local badge_y    = body_y + math.floor(body_h * 0.085)
    local badge_w    = 0
    if rating_str ~= "" then
        badge_w = draw_iguide_rating_badge(ass, rm, badge_y, badge_h, rating_str)
    end
    local badge_pad = (badge_w > 0) and (badge_w + math.max(12, math.floor(ww * 0.015))) or 0

    local left_meta = ""
    local sub_str   = trim(meta.subtitle)
    local slot_str  = trim(meta.time_slot)
    if meta.is_live then
        if slot_str ~= "" and sub_str ~= "" then
            left_meta = slot_str .. "   " .. sub_str
        elseif slot_str ~= "" then
            left_meta = slot_str
        elseif sub_str ~= "" then
            left_meta = "LIVE  " .. sub_str
        else
            left_meta = "LIVE"
        end
    else
        if sub_str ~= "" then
            left_meta = sub_str
        elseif slot_str ~= "" then
            left_meta = slot_str
        else
            left_meta = (mp.get_property_bool("pause", false)) and "PAUSED" or "ON DEMAND"
        end
        if total > 0 then
            left_meta = left_meta .. "   (" .. format_time(pos) .. " / " .. format_time(total) .. ")"
        end
    end

    local left_meta_max = math.max(100, inner_w - badge_pad)
    draw_text(ass, lm, row1_cy, 4, truncate_px(left_meta, left_meta_max, fs_slot, 0.42),
              fs_slot, C_IG_TEXT, A_OPAQUE, txt_opts)

    -- ── Body Row 2: 2 Large Full-Width Condensed Synopsis Lines ──────
    local syn_y1 = body_y + math.floor(body_h * 0.315)
    local syn_y2 = body_y + math.floor(body_h * 0.585)

    local summary_text = trim(meta.summary)
    if summary_text == "" then
        local has_sub = has_subtitle_tracks()
        summary_text = "Audio: " .. get_audio_str() .. (has_sub and ("  |  Subtitles: " .. get_sub_str()) or "")
    end

    -- Keep line 1 clear of the TV rating badge if badge extends down near line 1
    local syn_w1 = inner_w - ((badge_w > 0 and (badge_y + badge_h + 2) >= syn_y1) and badge_pad or 0)
    local syn_w2 = inner_w
    local syn_lines = wrap_lines(summary_text, {syn_w1, syn_w2}, fs_syn, 0.39)

    local syn_opts = {
        font   = "Liberation Sans Narrow",
        bold   = true,
        fscx   = 96,
        shad   = math.max(1.5, math.floor(wh * 0.0032)),
        blur   = 1.1,
        shad_c = C_IG_SHADOW,
        shad_a = "&H24&",
    }

    if syn_lines[1] then
        draw_text(ass, lm, syn_y1, 7, syn_lines[1], fs_syn, C_IG_TEXT, A_OPAQUE, syn_opts)
    end
    if syn_lines[2] then
        draw_text(ass, lm, syn_y2, 7, syn_lines[2], fs_syn, C_IG_TEXT, A_OPAQUE, syn_opts)
    end
end

-- ── OVERLAY 2: 1:1 Classic Comcast DVR / On Demand Green-Bar Scrubber ────────
-- Exact sampled ocean-teal header, steel-cerulean transport bar, chunky emerald
-- green progress bar with tall white playhead needle, and inverted-gradient
-- hanging blue tab with recessed teal play-icon box — ZERO harsh black borders.
local function draw_transport_bar(ass, ww, wh)
    local pos, total, _, progress = get_playback_times()
    local state = get_transport_state()

    -- Proportions measured directly from uploaded_media_1797292041443.png:
    --   bar width ~94% of screen; top_h : mid_h : tab_h ≈ 1 : 1.02 : 1.02
    local bar_w   = math.floor(ww * 0.935)
    local bar_x   = math.floor((ww - bar_w) / 2)
    local pad_l   = math.max(10, math.floor(bar_w * 0.013))
    local pad_r   = math.max(12, math.floor(bar_w * 0.018))

    local top_h   = math.max(28, math.floor(wh * 0.068))
    local mid_h   = math.max(30, math.floor(wh * 0.072))
    local tab_h   = math.max(28, math.floor(wh * 0.068))
    local total_h = top_h + mid_h + tab_h

    local top_y   = math.floor(wh * 0.954) - total_h
    local mid_y   = top_y + top_h
    local tab_y   = mid_y + mid_h

    local r_top   = math.max(6, math.floor(top_h * 0.22))
    local r_tab   = math.max(7, math.floor(tab_h * 0.24))

    -- ── Part A: Translucent Ocean-Teal Title Header Strip ────────────
    draw_vgradient_half_round(ass, bar_x, top_y, bar_w, top_h, r_top, true, TR_TEAL_BANDS, A_TR_TEAL)
    -- Soft glowing light-teal top highlight rim (no harsh black border!)
    draw_rect(ass, bar_x + r_top, top_y, bar_w - r_top * 2, math.max(1, math.floor(wh * 0.0025)),
              TR_TEAL_RIM, "&H2A&", 0)
    draw_rect(ass, bar_x, mid_y - 1, bar_w, 1, TR_TEAL_SEAM, "&H30&", 0)

    local top_cy   = top_y + math.floor(top_h * 0.52)
    local fs_title = math.max(16, math.floor(top_h * 0.72))
    local badge_kind = get_source_badge()
    local badge_w = 0

    if badge_kind == "LIVE" then
        local ch_label = get_channel_label()
        local live_txt = "LIVE"
        local fs_live  = math.max(13, math.floor(top_h * 0.58))
        local dot_r    = math.max(3, math.floor(top_h * 0.16))
        local right_x  = bar_x + bar_w - pad_r
        draw_text(ass, right_x, top_cy, 6, live_txt, fs_live, C_WHITE, A_OPAQUE,
                  {font = "Liberation Sans", bold = true, fscx = 94, shad = 1.2, blur = 0.8, shad_c = C_TR_SHADOW})
        local live_w = math.floor(#live_txt * fs_live * 0.56)
        draw_circle(ass, right_x - live_w - dot_r - 4, top_cy, dot_r, TR_LIVE_RED, A_OPAQUE)
        badge_w = live_w + dot_r * 2 + 12
        if ch_label ~= "" and ch_label:upper() ~= "LIVE TV" then
            local ch_str = ch_label .. "  "
            draw_text(ass, right_x - badge_w, top_cy, 6, ch_str, fs_live, C_TR_TEXT, A_OPAQUE,
                      {font = "Liberation Sans", bold = true, fscx = 94, shad = 1.2, blur = 0.8, shad_c = C_TR_SHADOW})
            badge_w = badge_w + math.floor(#ch_str * fs_live * 0.50)
        end
    elseif badge_kind == "YT" then
        local right_x = bar_x + bar_w - pad_r
        local yt_w    = math.max(44, math.floor(top_h * 1.55))
        local yt_h    = math.max(15, math.floor(top_h * 0.62))
        local yt_x    = right_x - yt_w
        local yt_y    = top_cy - math.floor(yt_h / 2)
        draw_round_rect(ass, yt_x, yt_y, yt_w, yt_h, 4, C_WHITE, A_OPAQUE, 0)
        local th = math.max(6, math.floor(yt_h * 0.54))
        local tw = math.max(6, math.floor(th * 0.90))
        local tx = yt_x + math.floor(yt_w * 0.16)
        draw_triangle(ass, tx, top_cy - math.floor(th / 2), tx + tw, top_cy, tx, top_cy + math.floor(th / 2), TR_TEAL_BANDS[3], A_OPAQUE)
        draw_text(ass, yt_x + math.floor(yt_w * 0.68), top_cy + 1, 5, "YT", math.max(10, math.floor(yt_h * 0.68)),
                  TR_TEAL_BANDS[3], A_OPAQUE, {font = "Liberation Sans", bold = true, shad = 0})
        badge_w = yt_w + 10
    else
        badge_w = draw_on_badge(ass, bar_x + bar_w - pad_r, top_cy, top_h) + 10
    end

    local title_max = math.max(100, bar_w - pad_l - pad_r - badge_w - 10)
    local title_txt = truncate_px(get_transport_title(), title_max, fs_title, 0.45)
    draw_text(ass, bar_x + pad_l, top_cy, 4, title_txt, fs_title, C_TR_TEXT, A_OPAQUE,
              {font = "Liberation Sans", bold = false, fscx = 93, shad = 1.4, blur = 0.9, shad_c = C_TR_SHADOW, shad_a = "&H30&"})

    -- ── Part B: Glossy Steel-Cerulean Transport Bar + Chunky Green Track ─
    draw_vgradient_rect(ass, bar_x, mid_y, bar_w, mid_h, TR_MID_BANDS, A_TR_MID)
    -- Soft top highlight sheen and subtle bottom shadow edge (zero hard black strokes)
    draw_rect(ass, bar_x, mid_y, bar_w, math.max(2, math.floor(wh * 0.003)), TR_MID_BANDS[1], "&H18&", 0)
    draw_rect(ass, bar_x, mid_y + mid_h - 1, bar_w, 1, TR_MID_BOT_SOFT, "&H20&", 0)

    local mid_cy  = mid_y + math.floor(mid_h * 0.50)
    local fs_time = math.max(15, math.floor(mid_h * 0.68))
    local time_opts = {
        font   = "Liberation Sans",
        bold   = true,
        fscx   = 92,
        shad   = 1.4,
        blur   = 0.9,
        shad_c = C_TR_SHADOW,
        shad_a = "&H2C&",
    }

    local left_label  = meta.is_live and (trim(meta.time_slot) ~= "" and trim(meta.time_slot) or "LIVE") or "0:00"
    local right_label = meta.is_live and "LIVE" or format_time(total)

    -- Reference ratio: green bar sits from ~13.8% to ~86.0% of bar width
    local side_w = math.max(60, math.floor(bar_w * 0.138))
    draw_text(ass, bar_x + side_w - math.max(10, math.floor(bar_w * 0.018)), mid_cy, 6,
              left_label, fs_time, C_TR_TEXT, A_OPAQUE, time_opts)
    draw_text(ass, bar_x + bar_w - side_w + math.max(10, math.floor(bar_w * 0.018)), mid_cy, 4,
              right_label, fs_time, C_TR_TEXT, A_OPAQUE, time_opts)

    -- Chunky emerald-green progress bar (~68% of middle bar height, matching ref2!)
    local g_x = bar_x + side_w
    local g_w = bar_w - (side_w * 2)
    local g_h = math.max(18, math.floor(mid_h * 0.68))
    local g_y = mid_y + math.floor((mid_h - g_h) / 2)

    -- Soft subtle teal-green recessed edge (no harsh black border!)
    draw_round_rect(ass, g_x - 1, g_y - 1, g_w + 2, g_h + 2, 4, TR_GRN_EDGE, "&H30&", 0)
    -- Full chunky Comcast emerald-green track
    draw_vgradient_rect(ass, g_x, g_y, g_w, g_h, TR_GRN_BANDS, A_OPAQUE)

    -- Subtly brighter played segment to left of playhead when mid-program
    local eff_progress = meta.is_live and 1.0 or progress
    local ph_rel = math.floor(g_w * eff_progress)
    if ph_rel > 4 then
        draw_vgradient_rect(ass, g_x, g_y, ph_rel, g_h, TR_GRN_PLAY_BANDS, A_OPAQUE)
    end

    -- Bright white vertical playhead needle extending clearly above & below green bar
    local ph_x   = g_x + math.max(3, math.min(g_w - 3, ph_rel))
    local ph_w   = math.max(2, math.floor(wh * 0.0044))
    local ph_top = mid_y + math.max(2, math.floor(mid_h * 0.06))
    local ph_bot = mid_y + mid_h - math.max(2, math.floor(mid_h * 0.06))
    local ph_h   = ph_bot - ph_top
    draw_rect(ass, ph_x - ph_w, ph_top, ph_w * 3, ph_h, TR_PLAYHEAD_GLOW, "&H75&", 0)
    draw_rect(ass, ph_x - math.floor(ph_w / 2), ph_top, ph_w, ph_h, TR_PLAYHEAD_CORE, A_OPAQUE, 0)

    -- ── Part C: Bottom-Lit Hanging Blue Transport Tab ────────────────
    -- Reference ratio: width ~24% of bar width; sits cleanly under left side at 0:00
    -- and tracks the playhead as you scrub.
    local tab_w   = math.max(132, math.floor(bar_w * 0.242))
    local tab_min = bar_x + math.max(12, math.floor(bar_w * 0.028))
    local tab_max = bar_x + bar_w - tab_w - math.max(12, math.floor(bar_w * 0.028))
    local tab_x   = math.floor(ph_x - tab_w * 0.50)
    if tab_x < tab_min then tab_x = tab_min end
    if tab_x > tab_max then tab_x = tab_max end

    -- Inverted gradient (darker shadow tucked under bar -> bright glossy lip at bottom)
    draw_vgradient_half_round(ass, tab_x, tab_y, tab_w, tab_h, r_tab, false, TR_TAB_BANDS, A_TR_TAB)
    -- Soft bottom shadow bevel (no black border!)
    draw_rect(ass, tab_x + r_tab, tab_y + tab_h - 1, tab_w - r_tab * 2, 1, TR_TAB_BOT_SOFT, "&H28&", 0)

    -- Right half of tab: recessed smooth ocean-teal play-icon box
    local box_w     = math.max(46, math.floor(tab_w * 0.42))
    local box_h     = math.max(18, math.floor(tab_h * 0.78))
    local box_pad_r = math.max(6, math.floor(tab_w * 0.042))
    local box_x     = tab_x + tab_w - box_w - box_pad_r
    local box_y     = tab_y + math.floor((tab_h - box_h) * 0.42)
    local box_r     = math.max(4, math.floor(box_h * 0.18))

    draw_round_rect(ass, box_x, box_y, box_w, box_h, box_r, TR_BOX_FILL, A_OPAQUE, 0)
    -- Soft inner recess top/left + light bottom/right highlight (matching ref2_left_crop.png)
    draw_rect(ass, box_x + box_r, box_y, box_w - box_r * 2, 1, TR_BOX_IN_DARK, "&H35&", 0)
    draw_rect(ass, box_x + box_r, box_y + box_h - 1, box_w - box_r * 2, 1, TR_BOX_IN_LIGHT, "&H38&", 0)

    -- Left half of tab: current timestamp
    local tab_cy = tab_y + math.floor(tab_h * 0.46)
    local cur_ts = meta.is_live and "LIVE" or format_time(pos)
    local ts_cx  = tab_x + math.floor((box_x - tab_x) * 0.52)
    draw_text(ass, ts_cx, tab_cy, 5, cur_ts, fs_time, C_TR_TEXT, A_OPAQUE, time_opts)

    -- Crisp white vector Play / Pause / FF / REW icon centered inside recessed teal box
    draw_transport_icon(ass, box_x + math.floor(box_w / 2), box_y + math.floor(box_h / 2), box_h, state)
end

-- ── OVERLAY 3: On-Demand Controls Drawer (Audio / Subtitles / Crop / Skip / Stop) ─
-- Kept completely separate from the pure i-Guide Info Banner; opens on DOWN / m
-- (and automatically on Skip Intro/Credits prompts).
local function draw_controls_drawer(ass, ww, wh)
    local pos, total, remain, progress = get_playback_times()
    local panel_h = math.floor(wh * 0.215)
    local panel_y = wh - panel_h
    local hdr_h   = math.floor(panel_h * 0.30)
    local seam_h  = 2
    local body_y  = panel_y + hdr_h + seam_h
    local body_h  = panel_h - hdr_h - seam_h

    local pad_x   = math.floor(ww * 0.05)
    local lm      = pad_x
    local rm      = ww - pad_x
    local inner_w = rm - lm

    -- Matching Comcast electric royal-blue chrome
    draw_vgradient_rect(ass, 0, panel_y, ww, hdr_h, IG_HDR_BANDS, A_IG_HDR)
    draw_rect(ass, 0, panel_y, ww, 2, IG_TOP_EDGE, "&H22&", 0)
    draw_rect(ass, 0, panel_y + hdr_h, ww, seam_h, IG_SEAM_MID, A_OPAQUE, 0)
    draw_vgradient_rect(ass, 0, body_y, ww, body_h, IG_BODY_BANDS, A_IG_BODY)
    draw_rect(ass, 0, wh - 2, ww, 2, IG_BOT_EDGE1, A_OPAQUE, 0)

    local hdr_cy   = panel_y + math.floor(hdr_h * 0.52)
    local fs_hdr   = math.max(16, math.floor(hdr_h * 0.64))
    local fs_sub   = math.max(12, math.floor(body_h * 0.19))
    local hdr_opts = {font = "Liberation Sans Narrow", bold = true, fscx = 96, shad = 1.5, blur = 1.0, shad_c = C_IG_SHADOW}

    local title_txt = truncate_px(get_clean_title(), math.floor(inner_w * 0.58), fs_hdr, 0.42)
    draw_text(ass, lm, hdr_cy, 4, title_txt, fs_hdr, C_IG_TEXT, A_OPAQUE, hdr_opts)

    local time_str = meta.is_live and (get_channel_label() .. " | LIVE")
                  or (format_time(pos) .. " / " .. format_time(total) .. " (-" .. format_time(remain) .. ")")
    draw_text(ass, rm, hdr_cy, 6, time_str, math.max(14, math.floor(fs_hdr * 0.88)), C_IG_TEXT, A_OPAQUE, hdr_opts)

    -- Current track readout + slim seek bar
    local has_sub = has_subtitle_tracks()
    local track_line = "Audio: " .. get_audio_str() .. (has_sub and ("   |   Subtitles: " .. get_sub_str()) or "")
    draw_text(ass, lm, body_y + math.floor(body_h * 0.18), 4,
              truncate_px(track_line, inner_w, fs_sub, 0.46), fs_sub, CT_MUTED, A_OPAQUE,
              {font = "Liberation Sans", bold = true, fscx = 94, shad = 1.2, blur = 0.8, shad_c = C_IG_SHADOW})

    if not meta.is_live then
        local sbar_y = body_y + math.floor(body_h * 0.34)
        local sbar_h = math.max(7, math.floor(body_h * 0.10))
        local sbar_r = math.floor(sbar_h / 2)
        local focused_bar = (focus_row == 0)
        draw_round_rect(ass, lm, sbar_y, inner_w, sbar_h, sbar_r, CT_BAR_BG, A_OPAQUE,
                        focused_bar and 1.5 or 1, focused_bar and CT_YELLOW_FILL or CT_PILL_RIM)
        local fill_w = math.floor((inner_w - 2) * progress)
        if fill_w > 0 then
            draw_round_rect(ass, lm + 1, sbar_y + 1, fill_w, math.max(2, sbar_h - 2),
                            math.max(1, math.floor((sbar_h - 2) / 2)),
                            focused_bar and CT_YELLOW_FILL or CT_BAR_GREEN, A_OPAQUE, 0)
        end
    end

    -- Interactive Comcast Pill Buttons Row
    local btn_h    = math.max(22, math.floor(body_h * 0.34))
    local btn_y    = body_y + body_h - btn_h - math.max(6, math.floor(body_h * 0.10))
    local btn_r    = math.floor(btn_h / 2)
    local btn_gap  = math.max(8, math.floor(inner_w * 0.015))
    local fs_btn   = math.max(12, math.floor(btn_h * 0.56))
    local stop_w   = math.max(58, math.floor(inner_w * 0.105))
    local left_btns = build_left_btns(has_sub, has_playlist(), inner_w)
    local stop_idx  = #left_btns + 1

    local bx = lm
    for i, btn in ipairs(left_btns) do
        local sel = (focus_row == 1 and focus_btn == i)
        draw_round_rect(ass, bx, btn_y, btn.width, btn_h, btn_r,
                        sel and CT_YELLOW_FILL or CT_PILL_BLUE, A_OPAQUE, 1.5,
                        sel and C_WHITE or CT_PILL_RIM)
        draw_text(ass, bx + math.floor(btn.width / 2), btn_y + math.floor(btn_h / 2) + 1, 5,
                  btn.label, fs_btn, sel and C_DARK_TEXT or C_WHITE, A_OPAQUE,
                  {font = "Liberation Sans", bold = true, shad = sel and 0 or 1.2, shad_c = C_IG_SHADOW})
        bx = bx + btn.width + btn_gap
    end

    local stop_x = rm - stop_w
    local stop_sel = (focus_row == 1 and focus_btn == stop_idx)
    draw_round_rect(ass, stop_x, btn_y, stop_w, btn_h, btn_r,
                    stop_sel and CT_YELLOW_FILL or CT_PILL_BLUE, A_OPAQUE, 1.5,
                    stop_sel and C_WHITE or CT_PILL_RIM)
    draw_text(ass, stop_x + math.floor(stop_w / 2), btn_y + math.floor(btn_h / 2) + 1, 5,
              "Stop", fs_btn, stop_sel and C_DARK_TEXT or C_WHITE, A_OPAQUE,
              {font = "Liberation Sans", bold = true, shad = stop_sel and 0 or 1.2, shad_c = C_IG_SHADOW})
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
    elseif osd_mode == "controls" then
        draw_controls_drawer(ass, ww, wh)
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
    mp.remove_key_binding("osd-menu")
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
        elseif osd_mode == "controls" then
            timeout = CONTROLS_TIMEOUT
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

local function controls_button_count()
    local ww = mp.get_osd_size()
    local inner_w = math.max(300, math.floor(ww * 0.90))
    return #build_left_btns(has_subtitle_tracks(), has_playlist(), inner_w) + 1
end

local function handle_osd_key(action)
    if osd_mode == "info" then
        if action == "down" or action == "menu" then
            osd_mode = "controls"
            focus_row = 1
            reset_idle_timer(CONTROLS_TIMEOUT)
            draw_osd()
            return
        elseif action == "left" then
            flash_trick("REW")
            mp.command("no-osd seek -" .. SEEK_SECONDS)
            osd_mode = "transport"
            reset_idle_timer(TRANSPORT_TIMEOUT)
            draw_osd()
            return
        elseif action == "right" then
            flash_trick("FF")
            mp.command("no-osd seek " .. SEEK_SECONDS)
            osd_mode = "transport"
            reset_idle_timer(TRANSPORT_TIMEOUT)
            draw_osd()
            return
        elseif action == "enter" or action == "space" then
            last_trick = ""
            mp.command("no-osd cycle pause")
            osd_mode = "transport"
            reset_idle_timer()
            draw_osd()
            return
        elseif action == "up" or action == "info" or action == "esc" then
            hide_osd()
            return
        end
    elseif osd_mode == "transport" then
        if action == "up" or action == "info" then
            osd_mode = "info"
            reset_idle_timer(INFO_TIMEOUT)
            draw_osd()
            return
        elseif action == "down" or action == "menu" then
            osd_mode = "controls"
            focus_row = 1
            reset_idle_timer(CONTROLS_TIMEOUT)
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
    elseif osd_mode == "controls" then
        reset_idle_timer(CONTROLS_TIMEOUT)
        if action == "up" then
            if focus_row == 1 and not meta.is_live then
                focus_row = 0
            else
                osd_mode = "info"
                reset_idle_timer(INFO_TIMEOUT)
            end
        elseif action == "down" then
            focus_row = 1
        elseif action == "left" then
            if focus_row == 0 and not meta.is_live then
                flash_trick("REW")
                mp.command("no-osd seek -" .. SEEK_SECONDS)
            else
                local total_btns = controls_button_count()
                focus_btn = focus_btn > 1 and (focus_btn - 1) or total_btns
            end
        elseif action == "right" then
            if focus_row == 0 and not meta.is_live then
                flash_trick("FF")
                mp.command("no-osd seek " .. SEEK_SECONDS)
            else
                local total_btns = controls_button_count()
                focus_btn = focus_btn < total_btns and (focus_btn + 1) or 1
            end
        elseif action == "enter" then
            if focus_row == 1 then
                local ww = mp.get_osd_size()
                local inner_w = math.max(300, math.floor(ww * 0.90))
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
        elseif action == "info" then
            osd_mode = "info"
            reset_idle_timer(INFO_TIMEOUT)
        elseif action == "menu" or action == "esc" then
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
    mp.add_forced_key_binding("m",     "osd-menu",  function() handle_osd_key("menu")  end)
end

local function show_osd(mode, timeout_override)
    mp.commandv("script-message", "240mp-osd-volume-hide")
    osd_mode = mode
    if mode == "controls" then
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
    show_osd(skip_active and "controls" or "info")
end)

mp.register_script_message("240mp-osd-controls-show", function()
    show_osd("controls", CONTROLS_TIMEOUT)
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
    if osd_mode == "controls" then draw_osd() end
end)

-- ── Idle / Default Key Bindings (when OSD is hidden) ─────────────────────────
-- UP / i open pure classic Comcast i-Guide Info Banner
mp.add_forced_key_binding("UP",   "open_info_up",     function() show_osd("info", INFO_TIMEOUT) end)
mp.add_forced_key_binding("i",    "open_info_i",      function() show_osd("info", INFO_TIMEOUT) end)
-- DOWN / m / MENU open interactive Track & Playback Controls Drawer (also used by Skip prompt)
mp.add_forced_key_binding("DOWN", "open_ctrl_down",   function() show_osd("controls", CONTROLS_TIMEOUT) end)
mp.add_forced_key_binding("m",    "open_ctrl_m",      function() show_osd("controls", CONTROLS_TIMEOUT) end)
mp.add_forced_key_binding("MENU", "open_ctrl_menu",   function() show_osd("controls", CONTROLS_TIMEOUT) end)

-- Scrubbing / transport keys open the classic Comcast green-bar scrubber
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

mp.observe_property("pause", "bool", function()
    if osd_mode ~= "none" then draw_osd() end
end)

-- Brief pure Comcast i-Guide info banner on stream start / channel tune
mp.register_event("file-loaded", function()
    local preview_mode = mp.get_opt("osc-preview-mode")
    if preview_mode == "info" or preview_mode == "controls" then
        show_osd(preview_mode, 60)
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
