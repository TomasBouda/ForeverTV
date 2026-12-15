using System.Text.RegularExpressions;
using MoonSharp.Interpreter;

namespace ForeverTV.Core.Tests;

public class AddonSourceTests
{
    private static string RepositoryPath(params string[] path)
    {
        var folder = new DirectoryInfo(AppContext.BaseDirectory);
        while (folder is not null && !File.Exists(Path.Combine(folder.FullName, "ForeverTV.slnx"))) folder = folder.Parent;
        return Path.Combine([folder!.FullName, .. path]);
    }

    private static string ReadRepositoryFile(params string[] path) => File.ReadAllText(RepositoryPath(path));

    private static string Source() => ReadRepositoryFile("addon", "ForeverTV", "ForeverTV.lua");

    private static Script RunAddon(string savedVariables = "{}")
    {
        var script = new Script();
        script.DoString(ReadRepositoryFile("tests", "ForeverTV.Core.Tests", "AddonTestHost.lua"));
        script.DoString("ForeverTVDB = " + savedVariables);
        script.DoString(Source());
        script.DoString("Login()");
        return script;
    }

    [Fact]
    public void Lua_source_compiles() => new Script().LoadString(Source());

    [Fact]
    public void Lua_source_follows_the_Lua_5_0_rules()
    {
        var code = Regex.Replace(Source(), "--.*", "");
        code = Regex.Replace(code, "\"[^\"\n]*\"", "\"\"");
        Assert.DoesNotContain("#", code);
        Assert.DoesNotContain("%", code);
    }

    [Fact]
    public void Marker_size_matches_the_detector()
    {
        Assert.Matches($@"local CELL = {MarkerDetector.CellSize}\b", Source());
    }

    [Fact]
    public void Painted_texture_references_resolve_to_power_of_two_uncompressed_32_bit_tga_files()
    {
        var script = RunAddon();
        var expected = new Dictionary<string, (int Width, int Height)>
        {
            ["rails"] = (256, 128), ["controls"] = (64, 256), ["antenna"] = (128, 128), ["badge"] = (256, 32),
            ["switches"] = (128, 128), ["volume"] = (256, 256), ["hatch"] = (512, 256), ["bits"] = (256, 256),
            ["icon"] = (64, 64), ["keys"] = (256, 128)
        };
        var referenced = new HashSet<string>();
        const string prefix = @"Interface\AddOns\ForeverTV\art\";
        foreach (var value in script.Globals.Get("Objects").Table.Values)
        {
            var texture = value.Table.Get("texture");
            if (texture.Type != DataType.String) continue;
            if (texture.String == @"Interface\Buttons\UI-OptionsButton") continue; // the game's gear icon
            if (texture.String == @"Interface\Minimap\MiniMap-TrackingBorder") continue; // the game's minimap button ring
            Assert.StartsWith(prefix, texture.String);
            var name = texture.String[prefix.Length..];
            Assert.True(expected.ContainsKey(name), "Undocumented texture: " + name);
            referenced.Add(name);
            if (name == "icon") continue; // Shown whole.
            var coordinates = value.Table.Get("texCoords").Table.Values.Select(v => v.Number).ToArray();
            Assert.Equal(4, coordinates.Length);
            Assert.All(coordinates, coordinate => Assert.InRange(coordinate, 0, 1));
            Assert.True(coordinates[0] < coordinates[1] && coordinates[2] < coordinates[3]);
        }
        Assert.Equal(expected.Keys.Order(), referenced.Order());
        foreach (var (name, size) in expected)
        {
            var bytes = File.ReadAllBytes(RepositoryPath("addon", "ForeverTV", "art", name + ".tga"));
            Assert.Equal(0, bytes[0]); // No image ID.
            Assert.Equal(0, bytes[1]); // No colour map.
            Assert.Equal(2, bytes[2]); // Uncompressed true colour.
            var width = bytes[12] | bytes[13] << 8;
            var height = bytes[14] | bytes[15] << 8;
            Assert.Equal(size, (width, height));
            Assert.True(width > 0 && (width & (width - 1)) == 0);
            Assert.True(height > 0 && (height & (height - 1)) == 0);
            Assert.Equal(32, bytes[16]);
            Assert.Equal(8, bytes[17]); // Eight alpha bits, bottom-up rows.
            Assert.Equal(18 + width * height * 4, bytes.Length);
        }
    }

    [Fact]
    public void Tv_skin_defaults_off_and_toggles_in_combat_without_changing_original_geometry()
    {
        var script = RunAddon("nil");
        script.DoString("""
            assert(not ForeverTVSkin:IsShown())
            assert(ForeverTVDB.skin == nil)
            local before = OriginalGeometry()
            Combat = true
            SlashCmdList.FOREVERTV("tv")
            assert(ForeverTVDB.skin == "tv")
            assert(ForeverTVSkin:IsShown())
            assert(not ForeverTVFrame:IsShown())
            assert(OriginalGeometry() == before)
            SlashCmdList.FOREVERTV("tv")
            assert(ForeverTVDB.skin == nil)
            assert(not ForeverTVSkin:IsShown())
            assert(OriginalGeometry() == before)
            """);
    }

    [Fact]
    public void Saved_tv_skin_restores_and_existing_commands_and_controls_work()
    {
        var script = RunAddon("{ skin = 'tv', paused = true, shown = true, width = 800, height = 500 }");
        script.DoString("""
            assert(ForeverTVSkin:IsShown())
            assert(ForeverTVFrame:IsShown())
            assert(ForeverTVFrame:GetWidth() == 800 and ForeverTVFrame:GetHeight() == 500)
            Combat = true
            local geometry = OriginalGeometry()
            SlashCmdList.FOREVERTV("tv")
            SlashCmdList.FOREVERTV("tv")
            assert(OriginalGeometry() == geometry)
            assert(ForeverTVFrame:IsShown() and ForeverTVDB.paused)
            local play, grip, state
            for _, object in ipairs(Objects) do
                if object.template == "UIPanelButtonTemplate" and not play then play = object end
                if object.scripts.OnMouseDown and not grip then grip = object end
                if object.kind == "Texture" and object.parent.width == 6 and object.parent.height == 6 and not state then
                    state = object
                end
            end
            assert(play.text == "Play" and state.colours[1][3] == 1)
            SlashCmdList.FOREVERTV("play")
            assert(not ForeverTVDB.paused and play.text == "Pause" and state.colours[1][3] == 0)
            SlashCmdList.FOREVERTV("pause")
            assert(ForeverTVDB.paused and play.text == "Play" and state.colours[1][3] == 1)
            play.scripts.OnClick(play)
            assert(not ForeverTVDB.paused and play.text == "Pause")
            SlashCmdList.FOREVERTV("")
            assert(not ForeverTVFrame:IsShown() and not ForeverTVDB.shown)
            SlashCmdList.FOREVERTV("tv")
            SlashCmdList.FOREVERTV("tv")
            assert(not ForeverTVFrame:IsShown() and ForeverTVDB.skin == "tv")
            SlashCmdList.FOREVERTV("")
            assert(ForeverTVFrame:IsShown() and ForeverTVDB.shown)
            local rail
            for _, object in ipairs(Objects) do
                if object.parent == ForeverTVSkin and object.mouse and object.scripts.OnDragStart then
                    rail = object
                    assert(object.drag == "LeftButton")
                    object.scripts.OnDragStart(object)
                    assert(ForeverTVFrame.movement == "moving")
                    object.scripts.OnDragStop(object)
                    assert(ForeverTVFrame.movement == nil)
                end
            end
            assert(rail)
            rail.scripts.OnDragStart(rail)
            SlashCmdList.FOREVERTV("tv")
            assert(ForeverTVFrame.movement == nil and not ForeverTVFrame.moving)
            SlashCmdList.FOREVERTV("tv")
            grip.scripts.OnMouseDown(grip)
            assert(ForeverTVFrame.movement == "BOTTOMRIGHT")
            grip.scripts.OnMouseUp(grip)
            assert(ForeverTVFrame.movement == nil)
            assert(ForeverTVDB.width == 800 and ForeverTVDB.height == 500)
            """);
    }

    [Theory]
    [InlineData(252, 243)]
    [InlineData(652, 420)]
    [InlineData(1100, 700)]
    public void Casing_art_enters_only_title_and_footer_and_preserves_markers_and_state(int width, int height)
    {
        var script = RunAddon("{ skin = 'tv', shown = true }");
        script.Globals["TestWidth"] = width;
        script.Globals["TestHeight"] = height;
        script.DoString("""
            ForeverTVFrame:SetSize(TestWidth, TestHeight)
            local frame = Bounds(ForeverTVFrame)
            local markers = 0
            for _, object in ipairs(Objects) do
                if IsDescendant(object, ForeverTVSkin) then
                    if object.kind == "Texture" then
                        local art = Bounds(object)
                        -- The rails may lie over the title (26) and footer (22), never lower or higher.
                        assert(art.left + art.width <= frame.left or art.left >= frame.left + frame.width
                            or art.top + art.height <= frame.top + 26 or art.top >= frame.top + frame.height - 22,
                            "Casing enters video or marker band, object " .. object.id)
                    end
                    for _, colour in ipairs(object.colours or {}) do
                        local red, green, blue = colour[1] * 255, colour[2] * 255, colour[3] * 255
                        assert(not (red > 200 and green < 70 and blue > 200))
                        assert(not (red < 70 and green > 200))
                    end
                elseif object.width == 18 and object.height == 6 then
                    markers = markers + 1
                    local marker = Bounds(object)
                    assert(marker.left == frame.left + 6 or marker.left == frame.left + frame.width - 24)
                    assert(marker.top == frame.top + 26 or marker.top == frame.top + frame.height - 28)
                end
            end
            assert(markers == 4)
            for _, object in ipairs(Objects) do
                if object.kind == "Frame" and object.width == 6 and object.height == 6 then
                    -- The play state, volume, protocol, subtitles and skip cells.
                    local state = Bounds(object)
                    assert((math.abs(state.left - frame.left - 24) < 0.001 or math.abs(state.left - frame.left - 30) < 0.001
                            or math.abs(state.left - frame.left - 36) < 0.001 or math.abs(state.left - frame.left - 42) < 0.001
                            or math.abs(state.left - frame.left - 48) < 0.001)
                        and math.abs(state.top - frame.top - 26) < 0.001,
                        "State position " .. state.left .. "," .. state.top .. " frame " .. frame.left .. "," .. frame.top)
                end
            end
            """);
    }

    [Fact]
    public void Tv_mode_hides_plain_controls_and_text_and_restores_them_in_combat()
    {
        var script = RunAddon("{ shown = true }");
        script.DoString("""
            local plain = {}
            for _, object in ipairs(Objects) do
                if object.parent == ForeverTVFrame and
                    (object.kind == "FontString" or object.template or object.scripts.OnMouseDown) then
                    table.insert(plain, object)
                end
                if object.kind == "FontString" and string.find(object.text or "", "Its picture appears here") then
                    table.insert(plain, object)
                end
            end
            local count = 0
            for _, object in ipairs(plain) do count = count + 1 end
            assert(count == 12)
            for _, object in ipairs(plain) do assert(object:IsShown()) end
            Combat = true
            local geometry = OriginalGeometry()
            SlashCmdList.FOREVERTV("tv")
            for _, object in ipairs(plain) do assert(not object:IsShown()) end
            assert(OriginalGeometry() == geometry)
            SlashCmdList.FOREVERTV("tv")
            for _, object in ipairs(plain) do assert(object:IsShown()) end
            assert(OriginalGeometry() == geometry)
            """);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void Casing_controls_drive_existing_pause_hide_resize_and_tooltip_behaviour(bool paused)
    {
        var script = RunAddon("{ skin = 'tv', shown = true, paused = " + (paused ? "true" : "false") + " }");
        Assert.Matches(@"tune:SetScript\(""OnClick"", function\(\) SetPaused\(not ForeverTVDB.paused\) end\)", Source());
        script.DoString("""
            Combat = true
            local tune, power, crank = ForeverTVTune, ForeverTVPower, ForeverTVResize
            local pointer, state
            for _, object in ipairs(Objects) do
                if object.parent == tune then pointer = object end
                if object.kind == "Texture" and object.parent.width == 6 and object.parent.height == 6 and not state then
                    state = object
                end
            end
            local paused = ForeverTVDB.paused
            assert(pointer.texCoords[1] == (paused and 0.5 or 0))
            tune.scripts.OnClick(tune)
            assert(ForeverTVDB.paused == not paused)
            assert(pointer.texCoords[1] == (paused and 0 or 0.5))
            assert(state.colours[1][3] == (paused and 0 or 1))
            SlashCmdList.FOREVERTV("pause")
            assert(pointer.texCoords[1] == 0.5 and state.colours[1][3] == 1)
            SlashCmdList.FOREVERTV("play")
            assert(pointer.texCoords[1] == 0 and state.colours[1][3] == 0)
            local messages = { "Play/Pause", "Power off (/ftv to turn on)", "Drag to resize" }
            for index, control in ipairs({ tune, power, crank }) do
                control.scripts.OnEnter(control)
                assert(GameTooltip:IsShown() and GameTooltip:GetOwner() == control)
                assert(GameTooltip.text == messages[index])
                control.scripts.OnLeave(control)
                assert(not GameTooltip:IsShown())
            end
            crank.scripts.OnMouseDown(crank, "LeftButton")
            assert(ForeverTVFrame.movement == "BOTTOMRIGHT" and ForeverTVFrame.sizing)
            ForeverTVFrame:SetSize(800, 500)
            crank.scripts.OnMouseUp(crank, "LeftButton")
            assert(ForeverTVFrame.movement == nil and not ForeverTVFrame.sizing)
            assert(ForeverTVDB.width == 800 and ForeverTVDB.height == 500)
            crank.scripts.OnMouseDown(crank, "LeftButton")
            crank.scripts.OnEnter(crank)
            SlashCmdList.FOREVERTV("tv")
            assert(ForeverTVFrame.movement == nil and not ForeverTVFrame.sizing)
            assert(not GameTooltip:IsShown())
            SlashCmdList.FOREVERTV("tv")
            crank.scripts.OnMouseDown(crank, "LeftButton")
            power.scripts.OnEnter(power)
            power.scripts.OnClick(power)
            assert(not ForeverTVFrame:IsShown() and not ForeverTVDB.shown)
            assert(ForeverTVFrame.movement == nil and not ForeverTVFrame.sizing)
            assert(not GameTooltip:IsShown())
            SlashCmdList.FOREVERTV("")
            assert(ForeverTVFrame:IsShown() and ForeverTVDB.skin == "tv")
            assert(not ForeverTVDB.paused)
            """);
    }
    [Theory]
    [InlineData(252, 243)]
    [InlineData(1100, 700)]
    public void Casing_runs_close_every_side_and_the_model_plate_shows_the_serial(int width, int height)
    {
        var script = RunAddon("{ skin = 'tv', shown = true, width = 800, height = 500 }");
        script.Globals["TestWidth"] = width;
        script.Globals["TestHeight"] = height;
        script.DoString("""
            ForeverTVFrame:SetSize(TestWidth, TestHeight)
            local frame = Bounds(ForeverTVFrame)
            -- Every shown casing texture together covers the four sides without a gap.
            local function Covered(x, y)
                for _, object in ipairs(Objects) do
                    if object.kind == "Texture" and object.shown and object.texture
                        and IsDescendant(object, ForeverTVSkin) then
                        local art = Bounds(object)
                        if x >= art.left and x < art.left + art.width and y >= art.top and y < art.top + art.height then
                            return true
                        end
                    end
                end
                return false
            end
            -- The 0.1.0 casing: rails of 28 (top), 22 (bottom), 22 (left) and the 60-pixel control column, with the top
            -- and bottom rails over the title (26) and footer (22).
            local x = frame.left - 22
            while x < frame.left + frame.width + 60 do
                assert(Covered(x, frame.top + 26 - 14) and Covered(x, frame.top + frame.height - 22 + 11), "Gap at x " .. x)
                x = x + 1
            end
            local y = frame.top + 26
            while y < frame.top + frame.height - 22 do
                assert(Covered(frame.left - 11, y) and Covered(frame.left + frame.width + 30, y), "Gap at y " .. y)
                y = y + 1
            end
            local badge
            for _, object in ipairs(Objects) do
                if object.kind == "FontString" and object.text == "Gazzik's TV" then badge = object.parent end
            end
            badge.scripts.OnEnter(badge)
            assert(GameTooltip.text == "Gazzik's TV")
            local serial = ForeverTVDB.serial
            assert(string.find(serial, "^GZK%-TV%-%x%x%x%x%-%x%x%x7"))
            assert(GameTooltip.lines[2] == "S/N " .. serial)
            badge.scripts.OnLeave(badge)
            badge.scripts.OnEnter(badge)
            assert(ForeverTVDB.serial == serial)
            """);
    }
    [Fact]
    public void Speaker_sets_the_volume_cell()
    {
        var script = RunAddon("{ skin = 'tv', shown = true }");
        script.DoString("""
            local function Cell()
                for _, object in ipairs(Objects) do
                    if object.kind == "Frame" and object.width == 6 and object.height == 6 then
                        local cell = Bounds(object)
                        if math.abs(cell.left - Bounds(ForeverTVFrame).left - 30) < 0.001 then return object end
                    end
                end
            end
            local holder = Cell()
            assert(holder and not holder:IsShown(), "no volume cell until the player sets one")
            local texture
            for _, object in ipairs(Objects) do if object.parent == holder then texture = object end end
            local speaker = Bounds(ForeverTVVolume)
            assert(speaker.width == 42 and speaker.height == 42, "a painted knob under TUNE")
            local knob
            for _, object in ipairs(Objects) do
                if object.parent == ForeverTVVolume and object.kind == "Texture" then knob = object end
            end
            local function Step()
                local u, v = knob.texCoords[1] * 256 - 2, knob.texCoords[3] * 256 - 2
                return math.floor(v / 64 + 0.5) * 4 + math.floor(u / 64 + 0.5)
            end
            assert(Step() == 10, "the pointer shows full volume")
            ForeverTVVolume.scripts.OnClick(ForeverTVVolume, "RightButton")
            assert(ForeverTVDB.volume == 9 and holder:IsShown())
            assert(Step() == 9, "the pointer turns with the volume")
            assert(math.abs(texture.colours[1][1] * 255 - (55 + 20 * 9)) < 0.001)
            assert(texture.colours[1][2] == 0 and texture.colours[1][3] == 0)
            ForeverTVVolume.scripts.OnMouseWheel(ForeverTVVolume, 1)
            ForeverTVVolume.scripts.OnClick(ForeverTVVolume, "LeftButton")
            assert(ForeverTVDB.volume == 10, "capped at full volume")
            SlashCmdList.FOREVERTV("vol 0")
            assert(ForeverTVDB.volume == 0 and Step() == 0)
            SlashCmdList.FOREVERTV("vol -")
            assert(ForeverTVDB.volume == 0)
            SlashCmdList.FOREVERTV("vol 4")
            ForeverTVVolume.scripts.OnEnter(ForeverTVVolume)
            assert(GameTooltip.text == "Volume 4 / 10")
            SlashCmdList.FOREVERTV("vol 6")
            assert(GameTooltip.text == "Volume 6 / 10", "the open tooltip follows the change")
            assert(ForeverTVVolumeBar == nil, "the VOL bar is drawn by the app in the video")
            """);
    }

    [Fact]
    public void Cc_switch_sets_the_subtitles_cell()
    {
        var script = RunAddon("{ skin = 'tv', shown = true }");
        script.DoString("""
            local holder
            for _, object in ipairs(Objects) do
                if object.kind == "Frame" and object.width == 6 and object.height == 6
                    and math.abs(Bounds(object).left - Bounds(ForeverTVFrame).left - 42) < 0.001 then holder = object end
            end
            assert(holder and not holder:IsShown(), "no subtitles cell until the player uses CC")
            local texture
            for _, object in ipairs(Objects) do if object.parent == holder then texture = object end end
            local label
            for _, object in ipairs(Objects) do
                if object.kind == "FontString" and object.text == "CC" then label = object end
            end
            assert(label, "the board has a CC switch")
            SlashCmdList.FOREVERTV("cc")
            assert(ForeverTVDB.cc == true and holder:IsShown())
            assert(texture.colours[1][1] == 1 and texture.colours[1][2] == 1 and texture.colours[1][3] == 0, "yellow is on")
            SlashCmdList.FOREVERTV("cc off")
            assert(ForeverTVDB.cc == false and holder:IsShown())
            assert(texture.colours[1][1] == 0.5 and texture.colours[1][2] == 0.5, "olive is off")
            local panel = ForeverTVSettings
            panel:Show()
            panel.buttons.cc.scripts.OnClick(panel.buttons.cc)
            assert(ForeverTVDB.cc == true and panel.buttons.cc.text == "Subtitles: on")
            """);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void Tooltips_never_cover_the_tv_wherever_it_stands(bool casing)
    {
        var script = RunAddon("{ shown = true" + (casing ? ", skin = 'tv'" : "") + " }");
        script.DoString("""
            -- The host resolves anchors without scales, so the tooltip gets the frame's own.
            GameTooltip.scale = ForeverTVFrame:GetEffectiveScale()
            local shown, hidden = 0, 0
            local function Check(left, top)
                ForeverTVFrame:ClearAllPoints()
                ForeverTVFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", left, -top)
                local tv = Bounds(ForeverTVFrame)
                for _, object in ipairs(Objects) do
                    local visible = object
                    while visible and visible.shown do visible = visible.parent end
                    if object.scripts.OnEnter and not visible and IsDescendant(object, ForeverTVFrame) then
                        object.scripts.OnEnter(object)
                        if GameTooltip:IsShown() then
                            shown = shown + 1
                            local tip = Bounds(GameTooltip)
                            assert(tip.left + tip.width <= tv.left + 0.001 or tip.left >= tv.left + tv.width - 0.001
                                or tip.top + tip.height <= tv.top + 0.001 or tip.top >= tv.top + tv.height - 0.001,
                                "tooltip over the TV at " .. left .. "," .. top .. ": " .. GameTooltip.text)
                            assert(tip.left >= -0.001 and tip.left + tip.width <= 1920.001 and tip.top >= -0.001
                                and tip.top + tip.height <= 1080.001, "tooltip off the screen: " .. GameTooltip.text)
                        else
                            hidden = hidden + 1
                        end
                        object.scripts.OnLeave(object)
                    end
                end
            end
            for _, left in ipairs({ 0, 22, 600, 1208, 1268 }) do
                for _, top in ipairs({ 0, 40, 330, 640, 660 }) do Check(left, top) end
            end
            assert(shown > 100 and hidden == 0, "a default TV always leaves room: " .. shown .. ", " .. hidden)
            ForeverTVFrame:SetSize(1900, 1060)
            Check(10, 10)
            assert(hidden > 0, "no room: no tooltip")
            """);
    }

    [Fact]
    public void Skip_keys_buttons_bindings_and_command_move_the_skip_cell()
    {
        var script = RunAddon("{ shown = true }");
        script.DoString("""
            local cell
            for _, object in ipairs(Objects) do
                if object.kind == "Texture" and object.parent.width == 6 and object.parent.kind == "Frame"
                    and math.abs(Bounds(object.parent).left - Bounds(ForeverTVFrame).left - 48) < 0.001 then cell = object end
            end
            local function Total()
                local c = cell.colours[1]
                assert(c[3] == 0)
                return math.floor((c[1] * 255 - 80) / 25 + 0.5) * 8 + math.floor((c[2] * 255 - 80) / 25 + 0.5)
            end
            assert(cell.parent:IsShown() and Total() == 0, "always shown, so the first press counts")
            local function Press(text, key)
                for _, object in ipairs(Objects) do
                    if object.text == text and object.kind == "Button" then object.scripts.OnClick(object) end
                end
                local face
                for _, object in ipairs(Objects) do
                    if object.parent == key and object.kind == "Texture" and not face then face = object end
                end
                local up = face.texCoords[3]
                key.scripts.OnMouseDown(key)
                assert(face.texCoords[3] > up, "the key goes down")
                key.scripts.OnMouseUp(key)
                assert(face.texCoords[3] == up)
                key.scripts.OnClick(key)
            end
            Press("+10s", ForeverTVSkip3)
            assert(Total() == 2, "the plain button and the casing's key")
            Press("+1m", ForeverTVSkip4)
            assert(Total() == 14)
            Press("-10s", ForeverTVSkip2)
            assert(Total() == 12)
            Press("-1m", ForeverTVSkip1)
            assert(Total() == 0)
            ForeverTV_Skip(-10)
            assert(Total() == 63, "wraps")
            SlashCmdList.FOREVERTV("skip 60")
            assert(Total() == 5)
            SlashCmdList.FOREVERTV("skip -30")
            assert(Total() == 2 and ForeverTVFrame:IsShown())
            """);
    }

    [Fact]
    public void Every_key_binding_calls_an_existing_function_and_has_a_name()
    {
        var script = RunAddon("{ shown = true }");
        var bindings = System.Xml.Linq.XDocument.Parse(ReadRepositoryFile("addon", "ForeverTV", "Bindings.xml")).Root!.Elements().ToList();
        Assert.Equal(6, bindings.Count);
        foreach (var binding in bindings)
        {
            Assert.Equal(DataType.String, script.Globals.Get("BINDING_NAME_" + binding.Attribute("name")!.Value).Type);
            Assert.Equal(DataType.String, script.Globals.Get("BINDING_HEADER_" + binding.Attribute("header")!.Value).Type);
            script.DoString(binding.Value);
        }
        script.DoString("""
            assert(not ForeverTVFrame:IsShown() and ForeverTVDB.paused, "toggled and paused")
            ForeverTV_Toggle()
            ForeverTV_PlayPause()
            assert(ForeverTVFrame:IsShown() and not ForeverTVDB.paused)
            """);
    }

    [Fact]
    public void The_minimap_button_toggles_pauses_moves_and_hides()
    {
        var script = RunAddon("{}");
        script.DoString("""
            local button = ForeverTVMinimapButton
            assert(button:IsShown() and not ForeverTVFrame:IsShown())
            button.scripts.OnClick(button, "LeftButton")
            assert(ForeverTVFrame:IsShown())
            button.scripts.OnClick(button, "RightButton")
            assert(ForeverTVDB.paused and ForeverTVFrame:IsShown())
            button.scripts.OnClick(button, "LeftButton")
            assert(not ForeverTVFrame:IsShown())
            local x, y = Minimap:GetCenter()
            CursorX, CursorY = x, y + 200
            button.scripts.OnDragStart(button)
            button.scripts.OnUpdate(button)
            button.scripts.OnDragStop(button)
            assert(math.abs(ForeverTVDB.minimapAngle - 90) < 0.001 and not button.scripts.OnUpdate)
            ForeverTVFrame.scale = 1 -- the host resolves anchors without scales
            button.scripts.OnEnter(button)
            assert(GameTooltip:IsShown() and GameTooltip.text == "Gazzik's TV")
            SlashCmdList.FOREVERTV("minimap")
            assert(not button:IsShown() and ForeverTVDB.noMinimap)
            local toggle = ForeverTVSettings.buttons.minimap
            toggle.scripts.OnClick(toggle)
            assert(button:IsShown() and toggle.text == "Minimap icon: on")
            """);
    }

    [Fact]
    public void The_plain_frame_has_a_volume_button()
    {
        var script = RunAddon("{ shown = true }");
        script.DoString("""
            local button = ForeverTVPlainVolume
            assert(button:IsShown() and button.text == "Vol 10")
            button.scripts.OnClick(button, "RightButton")
            assert(ForeverTVDB.volume == 9 and button.text == "Vol 9")
            button.scripts.OnMouseWheel(button, 1)
            assert(ForeverTVDB.volume == 10)
            SlashCmdList.FOREVERTV("tv")
            assert(not button:IsShown(), "the casing uses its speaker")
            """);
    }

    [Fact]
    public void The_gear_opens_the_plain_frame_settings()
    {
        var script = RunAddon("{ shown = true }");
        script.DoString("""
            local panel, buttons = ForeverTVSettings, ForeverTVSettings.buttons
            assert(ForeverTVGear:IsShown() and not panel:IsShown())
            ForeverTVGear.scripts.OnClick(ForeverTVGear)
            assert(panel:IsShown() and buttons.lock.text == "Lock: off" and buttons.tips.text == "Tooltips: on")
            local p = Bounds(panel)
            local f = Bounds(ForeverTVFrame)
            assert(p.left >= f.left + f.width or p.left + p.width <= f.left, "the panel lies beside the frame")
            buttons.sizes[3].scripts.OnClick(buttons.sizes[3])
            assert(ForeverTVDB.width == 972 and ForeverTVDB.height == 600, "SIZE L")
            buttons.lock.scripts.OnClick(buttons.lock)
            assert(ForeverTVDB.locked and buttons.lock.text == "Lock: on")
            buttons.reset.scripts.OnClick(buttons.reset)
            assert(ForeverTVDB.width == 972, "locked: no reset")
            buttons.lock.scripts.OnClick(buttons.lock)
            buttons.reset.scripts.OnClick(buttons.reset)
            assert(ForeverTVDB.width == 652 and ForeverTVDB.height == 420, "reset")
            buttons.tips.scripts.OnClick(buttons.tips)
            assert(ForeverTVDB.noTips and buttons.tips.text == "Tooltips: off")
            buttons.casing.scripts.OnClick(buttons.casing)
            assert(ForeverTVDB.skin == "tv" and not panel:IsShown() and not ForeverTVGear:IsShown())
            """);
    }

    [Fact]
    public void A_saved_volume_is_drawn_after_login()
    {
        var script = RunAddon("{ shown = true, volume = 3 }");
        script.DoString("""
            local found
            for _, object in ipairs(Objects) do
                if object.kind == "Texture" and object.parent and object.parent.width == 6 and object.colours
                    and object.colours[1][1] * 255 > 114 and object.colours[1][1] * 255 < 116 then found = object end
            end
            assert(found and found.parent:IsShown())
            """);
    }

    [Fact]
    public void An_oversized_frame_is_cut_to_the_screen_and_reset_restores_the_default()
    {
        // A player dragged the frame past the screen and could not reach the crank any more (Discord, 2026-11-29).
        var script = RunAddon("{ shown = true, left = -400, top = 2000, width = 5000, height = 4000 }");
        script.DoString("""
            assert(ForeverTVFrame.width == 1920 - 120 and ForeverTVFrame.height == 1080 - 160, "cut to the screen")
            assert(ForeverTVFrame.maximum[1] == 1800 and ForeverTVFrame.maximum[2] == 920, "the crank stops there")
            SlashCmdList.FOREVERTV("reset")
            assert(ForeverTVFrame.width == 652 and ForeverTVFrame.height == 420, "default size")
            assert(ForeverTVDB.width == 652 and ForeverTVDB.height == 420, "saved")
            assert(ForeverTVFrame:IsShown(), "reset does not hide the TV")
            """);
    }

    [Fact]
    public void Settings_drawer_slides_out_with_the_board_and_the_rat_under_it()
    {
        var script = RunAddon("{ skin = 'tv', shown = true }");
        script.DoString("""
            local function Find(predicate)
                for _, object in ipairs(Objects) do if predicate(object) then return object end end
            end
            local function Run(seconds)
                local driver = Find(function(o) return o.scripts.OnUpdate ~= nil end)
                local t = 0
                while t < seconds do driver.scripts.OnUpdate(driver, 0.05); t = t + 0.05 end
            end
            local function Label(text)
                return Find(function(o) return o.kind == "FontString" and o.text == text end)
            end
            local latch = Find(function(o) return o.scripts.OnEnter and o.texture and false end)
            for _, object in ipairs(Objects) do
                if object.kind == "Button" and object.texture and object.texture.texCoords then
                    local tip = object.scripts.OnEnter
                    if tip then
                        tip(object)
                        if GameTooltip.text == "Settings drawer" then latch = object end
                    end
                end
            end
            assert(latch, "latch")
            local frame = Bounds(ForeverTVFrame)
            local column = ForeverTVTune.parent
            assert(column:IsShown())
            assert(not ForeverTVDrawerSlot:IsShown())
            latch.scripts.OnClick(latch)
            Run(0.5)
            assert(column:IsShown() and ForeverTVDrawerSlot:IsShown(), "the drawer slides out beside the column")
            local slot = Bounds(ForeverTVDrawerSlot)
            assert(slot.left >= frame.left + frame.width + 57, "the drawer lies right of the casing")
            local board = Label("LOCK").parent
            assert(board:IsShown() and Label("RESET") and Label("SIZE"))
            assert(not ForeverTVRatBay:IsShown(), "the rat waits behind the shut board")
            -- Nothing of the drawer enters the frame.
            for _, object in ipairs(Objects) do
                if object.kind == "Texture" and IsDescendant(object, ForeverTVDrawerSlot) and object.texture then
                    local art = Bounds(object)
                    assert(art.left >= frame.left + frame.width or art.top + art.height <= frame.top
                        or art.top >= frame.top + frame.height or art.left + art.width <= frame.left)
                end
            end
            -- The switches change the settings.
            local switches = {}
            for _, object in ipairs(Objects) do
                if object.parent == board and object.kind == "Button" and object.get then table.insert(switches, object) end
            end
            assert(switches[4], "four switches")
            switches[1].scripts.OnClick(switches[1])
            assert(ForeverTVDB.locked)
            ForeverTVFrame.scripts.OnDragStart(ForeverTVFrame)
            assert(ForeverTVFrame.movement == nil, "locked")
            switches[1].scripts.OnClick(switches[1])
            assert(not ForeverTVDB.locked)
            switches[2].scripts.OnClick(switches[2])
            assert(ForeverTVDB.noAntenna)
            switches[3].scripts.OnClick(switches[3])
            assert(ForeverTVDB.noTips)
            ForeverTVTune.scripts.OnEnter(ForeverTVTune)
            assert(GameTooltip.text ~= "Play/Pause" or not GameTooltip:IsShown())
            switches[3].scripts.OnClick(switches[3])
            -- The SIZE jumper sets a picture size.
            local large
            for _, object in ipairs(Objects) do
                if object.parent == board and object.kind == "Button" and object.width == 12 and object.height == 20 then
                    large = object
                end
            end
            large.scripts.OnClick(large)
            assert(ForeverTVDB.width == 972 and ForeverTVDB.height == 600)
            -- The pull ring opens the board; behind it the rat runs while the TV plays.
            local ring = Find(function(o) return o.parent == board and o.width == 20 and o.height == 20 end)
            ring.scripts.OnClick(ring)
            Run(0.5)
            assert(ForeverTVRatBay:IsShown() and not board:IsShown())
            local rat = Find(function(o) return o.parent == ForeverTVRat and o.kind == "Texture" end)
            local wheel = Find(function(o) return o.parent == ForeverTVRatBay and o.kind == "Texture" and o.rotation end)
            assert(wheel and rat.texCoords[2] - rat.texCoords[1] > 0)
            SlashCmdList.FOREVERTV("pause")
            Run(0.2)
            local function Pose() return table.concat(rat.texCoords, ",") end
            local idle = Pose()
            SlashCmdList.FOREVERTV("play")
            Run(0.2)
            assert(Pose() ~= idle, "running")
            -- The latch shuts everything; the CASE switch takes the casing off.
            latch.scripts.OnClick(latch)
            Run(0.5)
            assert(column:IsShown() and not ForeverTVRatBay:IsShown() and not ForeverTVDrawerSlot:IsShown())
            latch.scripts.OnClick(latch)
            Run(0.5)
            switches[4].scripts.OnClick(switches[4])
            assert(ForeverTVDB.skin == nil and not ForeverTVSkin:IsShown())
            SlashCmdList.FOREVERTV("tv")
            assert(column:IsShown())
            """);
    }
}
