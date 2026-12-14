-- Comcast On Demand / i-Guide styled playback OSD (lower-third trick-play bar)
-- Preserves all 240-MP controls: Seek, Skip Intro/Credits, Audio, Subtitles, Crop, Playlist, Stop.
local assdraw = require 'mp.assdraw'
local mp_utils = require 'mp.utils'

-- Optional map of external sub-file URL -> friendly track name, written by the app
-- so the OSC can show a real subtitle name instead of mpv's URL-derived title.
local subinfo = {}
do
    local path = mp.get_opt("subinfo-file")
    if path then
        local f = io.open(path, "r")
        if f then
            local parsed = mp_utils.parse_json(f:read("*a") or "")
            f:close()
            if type(parsed) == "table" then subinfo = parsed end
        end
    end
end

local menu_visible = false
local focus_row = 0  -- 0: Seek Bar, 1: Buttons
local focus_btn = 1  -- index into visible left buttons + STOP; varies with track availability
local update_timer = nil
local idle_timer = nil
local skip_active = false
local last_trick = "" -- "REW" | "FF" | ""
local trick_timer = nil

local SEEK_SECONDS = 10
local MENU_TIMEOUT = 5

-- Comcast On Demand palette in ASS BGR (&HBBGGRR&) format
local C_WHITE       = "&HFFFFFF&"
local C_DARK_TEXT   = "&H1C1511&" -- #11151C
local C_SHADOW      = "&H291307&" -- #071329
local C_NAVY_PANEL  = "&H653114&" -- #143165
local C_NAVY_DARK   = "&H4B230E&" -- #0E234B
local C_STEEL_HDR   = "&HB8784E&" -- #4E78B8
local C_PILL_BLUE   = "&H965129&" -- #295196
local C_BORDER_SILV = "&HE2C6B0&" -- #B0C6E2
local C_YELLOW_FILL = "&H81E9F7&" -- #F7E981
local C_YELLOW_TEXT = "&H8BEDF6&" -- #F6ED8B
local C_MUTED_BLUE  = "&HF5DBC7&" -- #C7DBF5
local C_BADGE_RED   = "&H1E24DF&" -- #DF241E

local A_OPAQUE      = "&H00&"
local A_PANEL       = "&H18&" -- ~90% opacity classic cable OSD
local A_HEADER      = "&H12&"
local A_DIM         = "&H66&"

local function ass_escape(s)
    if not s then return "" end
    return tostring(s):gsub("\\", "\\\\"):gsub("{", "\\{"):gsub("}", "\\}")
end

local function get_audio_str()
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
    if title    ~= "" then parts[#parts+1] = title end
    if lang     ~= "" then parts[#parts+1] = lang  end
    if codec    ~= "" then parts[#parts+1] = codec end
    if channels  > 0  then parts[#parts+1] = channels .. "ch" end
    return table.concat(parts, " ")
end

local function get_sub_str()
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
    if title ~= "" then parts[#parts+1] = title end
    if lang  ~= "" then parts[#parts+1] = lang  end
    if codec ~= "" then parts[#parts+1] = codec end
    return table.concat(parts, " ")
end

local function get_media_title()
    local t = mp.get_property("media-title", "") or ""
    if t == "" or t:match("^https?://") then
        return "On Demand"
    end
    if #t > 44 then
        return t:sub(1, 43) .. "..."
    end
    return t
end

local function get_transport_label()
    if last_trick == "REW" then return "<< REW" end
    if last_trick == "FF"  then return "FF >>"  end
    local paused = mp.get_property_bool("pause", false)
    if paused then return "|| PAUSE" end
    return "> PLAY"
end

local sub_cycle   = mp.get_opt("sub-cycle") == "1"
local audio_cycle = mp.get_opt("audio-cycle") == "1"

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

local function has_subtitle_tracks()
    if sub_cycle then return true end
    local tracks = mp.get_property_native("track-list", {})
    for _, t in ipairs(tracks) do
        if t.type == "sub" then return true end
    end
    return false
end

local function has_playlist()
    return (mp.get_property_number("playlist-count", 1) or 1) > 1
end

local hide_crop = mp.get_opt("hide-crop") == "1"

local function build_left_btns(has_sub, has_pl, bar_w)
    local btns = {}
    if skip_active then
        btns[#btns + 1] = {label="Skip", width=math.floor(bar_w * 0.11), action=function()
            mp.commandv("script-message", "skip-segment")
        end}
    end
    btns[#btns + 1] = {label="Audio", width=math.floor(bar_w * 0.125), action=btn_actions[1]}
    if has_sub then
        table.insert(btns, {label="Subtitles", width=math.floor(bar_w * 0.165), action=btn_actions[2]})
    end
    if not hide_crop then
        table.insert(btns, {label="Crop", width=math.floor(bar_w * 0.11), action=btn_actions[3]})
    end
    if has_pl then
        table.insert(btns, {label="<", width=math.floor(bar_w * 0.065), action=btn_actions[5]})
        table.insert(btns, {label=">", width=math.floor(bar_w * 0.065), action=btn_actions[6]})
    end
    return btns
end

local transcode_offset = tonumber(mp.get_opt("transcode-offset") or "0") or 0

local stable_duration = nil
mp.observe_property("duration", "number", function(_, value)
    if value and value > 0 and not stable_duration then
        stable_duration = value
    end
end)
mp.register_event("start-file", function() stable_duration = nil end)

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

local function draw_rect(ass, x, y, w, h, fc, fa, bs, bc)
    ass:new_event()
    ass:pos(x, y)
    ass:append(string.format(
        "{\\bord%d\\3c%s\\3a&H00&\\1c%s\\1a%s\\shad0}",
        bs, bc, fc, fa))
    ass:draw_start()
    ass:rect_cw(0, 0, w, h)
    ass:draw_stop()
end

local function draw_round_rect(ass, x, y, w, h, r, fc, fa, bs, bc)
    ass:new_event()
    ass:pos(x, y)
    ass:append(string.format(
        "{\\bord%d\\3c%s\\3a&H00&\\1c%s\\1a%s\\shad0}",
        bs, bc, fc, fa))
    ass:draw_start()
    ass:round_rect_cw(0, 0, w, h, r)
    ass:draw_stop()
end

local function draw_text(ass, x, y, anchor, text, fs, fc, fa, shadow)
    local sh = shadow and ("\\shad1\\4c" .. C_SHADOW .. "\\4a&H20&") or "\\shad0"
    ass:new_event()
    ass:append(string.format(
        "{\\an%d\\pos(%d,%d)\\fnLiberation Sans\\b1\\fs%d\\1c%s\\1a%s%s\\bord0}%s",
        anchor, x, y, fs, fc, fa, sh, ass_escape(text)))
end

local function draw_menu()
    local ass = assdraw.ass_new()
    local ww, wh = mp.get_osd_size()
    if ww == 0 or wh == 0 then return end

    -- Keep 4:3-proportion lower-third panel centered nicely on widescreen displays too
    local stage_w = math.min(ww, math.floor(wh * 1.48))
    local panel_w = math.floor(stage_w * 0.88)
    local panel_x = math.floor((ww - panel_w) / 2)
    local panel_h = math.floor(wh * 0.265)
    local panel_y = math.floor(wh * 0.695)

    local pad_x   = math.floor(panel_w * 0.032)
    local lm      = panel_x + pad_x
    local rm      = panel_x + panel_w - pad_x
    local bar_w   = rm - lm

    local fs      = math.max(12, math.floor(wh * 0.030))
    local fs_sm   = math.max(10, math.floor(wh * 0.024))
    local border  = 2

    -- ── Main Comcast Navy Beveled Lower-Third Panel ───────────────────
    draw_round_rect(ass, panel_x, panel_y, panel_w, panel_h, 8,
                    C_NAVY_PANEL, A_PANEL, border, C_BORDER_SILV)

    -- Metallic Steel-Blue Top Header Strip inside panel
    local hdr_h = math.floor(panel_h * 0.28)
    draw_rect(ass, panel_x + border, panel_y + border,
              panel_w - border * 2, hdr_h, C_STEEL_HDR, A_HEADER, 0, C_STEEL_HDR)

    -- Mini red ON DEMAND badge on top-left of panel header
    local badge_w = math.floor(panel_w * 0.145)
    local badge_h = math.floor(hdr_h * 0.72)
    local badge_y = panel_y + border + math.floor((hdr_h - badge_h) / 2)
    draw_round_rect(ass, lm, badge_y, badge_w, badge_h, 3,
                    C_BADGE_RED, A_OPAQUE, 1, C_WHITE)
    draw_text(ass, lm + math.floor(badge_w / 2), badge_y + math.floor(badge_h / 2),
              5, "ON DEMAND", math.max(9, math.floor(fs_sm * 0.85)), C_WHITE, A_OPAQUE, false)

    -- Program Title & Transport Status (PLAY / PAUSE / FF / REW)
    local hdr_cy = panel_y + border + math.floor(hdr_h / 2)
    draw_text(ass, lm + badge_w + math.floor(pad_x * 0.65), hdr_cy,
              4, get_media_title(), fs, C_WHITE, A_OPAQUE, true)
    draw_text(ass, rm, hdr_cy, 6, get_transport_label(), fs, C_YELLOW_TEXT, A_OPAQUE, true)

    -- ── Track info strip (Audio / Subtitles) ──────────────────────────
    local has_sub  = has_subtitle_tracks()
    local info_y   = panel_y + hdr_h + math.floor(panel_h * 0.105)
    local track_line = "Audio: " .. get_audio_str()
    if has_sub then
        track_line = track_line .. "   |   Subtitles: " .. get_sub_str()
    end
    draw_text(ass, lm, info_y, 4, track_line, fs_sm, C_MUTED_BLUE, A_OPAQUE, true)

    -- ── Elapsed / Remaining / Total time ──────────────────────────────
    local total    = stable_duration or (mp.get_property_number("duration", 0) or 0)
    local time_pos = math.min(math.max(0, (mp.get_property_number("time-pos", 0) or 0) + transcode_offset), total)
    local remain   = math.max(0, total - time_pos)
    local percent  = (total > 0) and math.min(100, math.max(0, time_pos / total * 100)) or 0

    local time_str = format_time(time_pos) .. " / " .. format_time(total) .. " (-" .. format_time(remain) .. ")"
    draw_text(ass, rm, info_y, 6, time_str, fs_sm, C_WHITE, A_OPAQUE, true)

    -- ── Seek Progress Bar (Butter-Yellow fill on recessed dark navy) ──
    local bar_y   = panel_y + hdr_h + math.floor(panel_h * 0.215)
    local bar_h   = math.max(12, math.floor(panel_h * 0.145))
    local bar_bc  = (focus_row == 0) and C_YELLOW_FILL or C_BORDER_SILV
    draw_round_rect(ass, lm, bar_y, bar_w, bar_h, math.floor(bar_h / 2),
                    C_NAVY_DARK, A_OPAQUE, border, bar_bc)

    local inset      = border + 2
    local inner_w    = bar_w - 2 * inset
    local fill_w     = math.max(0, math.floor(inner_w * (percent / 100)))
    local fill_alpha = (focus_row == 0) and A_OPAQUE or A_DIM
    if fill_w > 0 then
        draw_round_rect(ass, lm + inset, bar_y + inset, fill_w, bar_h - 2 * inset,
                        math.floor((bar_h - 2 * inset) / 2),
                        C_YELLOW_FILL, fill_alpha, 0, C_YELLOW_FILL)
    end

    -- ── Comcast Glossy Pill Buttons Row ───────────────────────────────
    local btn_y      = panel_y + hdr_h + math.floor(panel_h * 0.43)
    local btn_h      = math.max(20, math.floor(panel_h * 0.225))
    local btn_r      = math.floor(btn_h / 2)
    local btn_gap    = math.floor(bar_w * 0.020)
    local stop_w     = math.floor(bar_w * 0.12)
    local left_btns  = build_left_btns(has_sub, has_playlist(), bar_w)
    local stop_idx   = #left_btns + 1

    local bx = lm
    for i, btn in ipairs(left_btns) do
        local sel    = (focus_row == 1 and focus_btn == i)
        local fill_c = sel and C_YELLOW_FILL or C_PILL_BLUE
        local bord_c = sel and C_WHITE       or C_BORDER_SILV
        local text_c = sel and C_DARK_TEXT   or C_WHITE

        draw_round_rect(ass, bx, btn_y, btn.width, btn_h, btn_r,
                        fill_c, A_OPAQUE, border, bord_c)
        draw_text(ass, bx + math.floor(btn.width / 2), btn_y + math.floor(btn_h / 2), 5,
                  btn.label, fs_sm, text_c, A_OPAQUE, not sel)
        bx = bx + btn.width + btn_gap
    end

    local stop_x = rm - stop_w
    local sel    = (focus_row == 1 and focus_btn == stop_idx)
    local fill_c = sel and C_YELLOW_FILL or C_PILL_BLUE
    local bord_c = sel and C_WHITE       or C_BORDER_SILV
    local text_c = sel and C_DARK_TEXT   or C_WHITE

    draw_round_rect(ass, stop_x, btn_y, stop_w, btn_h, btn_r,
                    fill_c, A_OPAQUE, border, bord_c)
    draw_text(ass, stop_x + math.floor(stop_w / 2), btn_y + math.floor(btn_h / 2), 5,
              "Stop", fs_sm, text_c, A_OPAQUE, not sel)

    mp.set_osd_ass(ww, wh, ass.text)
end

local function flash_trick(kind)
    last_trick = kind
    if trick_timer then trick_timer:kill() end
    trick_timer = mp.add_timeout(1.2, function()
        last_trick = ""
        if menu_visible then draw_menu() end
    end)
end

local function reset_idle_timer()
    if idle_timer then idle_timer:kill() end
    idle_timer = mp.add_timeout(MENU_TIMEOUT, function()
        if menu_visible then
            menu_visible = false
            mp.set_osd_ass(0, 0, "")
            if update_timer then update_timer:stop() end
            mp.remove_key_binding("menu-up")
            mp.remove_key_binding("menu-down")
            mp.remove_key_binding("menu-left")
            mp.remove_key_binding("menu-right")
            mp.remove_key_binding("menu-enter")
            mp.remove_key_binding("menu-esc")
            mp.remove_key_binding("menu-bs")
        end
    end)
end

local function update_nav(action)
    reset_idle_timer()

    if action == "up" then
        focus_row = 0
    elseif action == "down" then
        focus_row = 1
    elseif action == "left" then
        if focus_row == 0 then
            flash_trick("REW")
            mp.command("seek -" .. SEEK_SECONDS)
        else
            local has_sub = has_subtitle_tracks()
            local has_pl  = has_playlist()
            local ww, wh  = mp.get_osd_size()
            local stage_w = math.min(ww, math.floor(wh * 1.48))
            local bar_w   = math.floor(stage_w * 0.88 * 0.936)
            local total   = #build_left_btns(has_sub, has_pl, bar_w) + 1
            focus_btn = focus_btn > 1 and focus_btn - 1 or total
        end
    elseif action == "right" then
        if focus_row == 0 then
            flash_trick("FF")
            mp.command("seek " .. SEEK_SECONDS)
        else
            local has_sub = has_subtitle_tracks()
            local has_pl  = has_playlist()
            local ww, wh  = mp.get_osd_size()
            local stage_w = math.min(ww, math.floor(wh * 1.48))
            local bar_w   = math.floor(stage_w * 0.88 * 0.936)
            local total   = #build_left_btns(has_sub, has_pl, bar_w) + 1
            focus_btn = focus_btn < total and focus_btn + 1 or 1
        end
    elseif action == "enter" and focus_row == 1 then
        local has_sub   = has_subtitle_tracks()
        local has_pl    = has_playlist()
        local ww, wh    = mp.get_osd_size()
        local stage_w   = math.min(ww, math.floor(wh * 1.48))
        local bar_w     = math.floor(stage_w * 0.88 * 0.936)
        local btns      = build_left_btns(has_sub, has_pl, bar_w)
        local total     = #btns + 1
        local clamped   = math.min(focus_btn, total)
        if clamped <= #btns then
            btns[clamped].action()
        else
            btn_actions[4]()
        end
    end

    draw_menu()
end

local function toggle_menu()
    if menu_visible then
        menu_visible = false
        mp.set_osd_ass(0, 0, "")
        if update_timer then update_timer:stop() end
        if idle_timer   then idle_timer:kill()   end
        mp.remove_key_binding("menu-up")
        mp.remove_key_binding("menu-down")
        mp.remove_key_binding("menu-left")
        mp.remove_key_binding("menu-right")
        mp.remove_key_binding("menu-enter")
        mp.remove_key_binding("menu-esc")
        mp.remove_key_binding("menu-bs")
    else
        mp.commandv("script-message", "240mp-osd-volume-hide")
        menu_visible = true
        focus_row    = 1
        draw_menu()
        update_timer = mp.add_periodic_timer(0.5, draw_menu)
        reset_idle_timer()

        mp.add_forced_key_binding("UP",    "menu-up",    function() update_nav("up")    end)
        mp.add_forced_key_binding("DOWN",  "menu-down",  function() update_nav("down")  end)
        mp.add_forced_key_binding("LEFT",  "menu-left",  function() update_nav("left")  end, {repeatable = true})
        mp.add_forced_key_binding("RIGHT", "menu-right", function() update_nav("right") end, {repeatable = true})
        mp.add_forced_key_binding("ENTER", "menu-enter", function() update_nav("enter") end)
        mp.add_forced_key_binding("ESC",   "menu-esc",   toggle_menu)
        mp.add_forced_key_binding("BS",    "menu-bs",    toggle_menu)
    end
end

mp.register_script_message("240mp-osd-menu-hide", function()
    if menu_visible then toggle_menu() end
end)

mp.register_script_message("240mp-osd-menu-show", function()
    if menu_visible then
        reset_idle_timer()
        draw_menu()
    else
        toggle_menu()
    end
end)

mp.add_forced_key_binding("UP",   "open_menu_up",   toggle_menu)
mp.add_forced_key_binding("DOWN", "open_menu_down", toggle_menu)

mp.add_key_binding("ESC", "bg-esc", function() mp.command("quit") end)
mp.add_key_binding("BS",  "bg-bs",  function() mp.command("quit") end)

mp.register_script_message("skip-overlay-state", function(state)
    skip_active = (state == "1")
    if skip_active then focus_btn = 1 end
end)
