"""Execute Skinning Rotation with simulated independent clients and a party bus."""
import ctypes
import os
import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def run_lua(scenario, before=''):
    modern=os.environ.get('WOWAGENT_LUA54_DLL')
    dll=modern or os.environ.get('WOWAGENT_LUA51_DLL')
    if not dll:
        raise unittest.SkipTest('Set WOWAGENT_LUA51_DLL to an existing trusted Lua 5.1 runtime')
    lua=ctypes.CDLL(dll)
    lua.luaL_newstate.restype=ctypes.c_void_p
    lua.luaL_openlibs.argtypes=[ctypes.c_void_p]
    loadbuffer=lua.luaL_loadbufferx if modern else lua.luaL_loadbuffer
    pcall=lua.lua_pcallk if modern else lua.lua_pcall
    loadbuffer.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_size_t,ctypes.c_char_p]
    if modern: loadbuffer.argtypes.append(ctypes.c_char_p)
    loadbuffer.restype=ctypes.c_int
    pcall.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int]
    if modern: pcall.argtypes.extend([ctypes.c_longlong,ctypes.c_void_p])
    pcall.restype=ctypes.c_int
    lua.lua_tolstring.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.POINTER(ctypes.c_size_t)]
    lua.lua_tolstring.restype=ctypes.c_void_p
    lua.lua_close.argtypes=[ctypes.c_void_p]
    state=lua.luaL_newstate()
    if not state:
        raise RuntimeError('Lua runtime allocation failed')
    try:
        lua.luaL_openlibs(state)
        source='\n'.join((ROOT/name).read_text(encoding='utf-8') for name in ('SkinningValue.lua','SkinningCorpses.lua','SkinningHistory.lua','SkinningOptions.lua','SkinningRotation.lua'))
        mock=(ROOT/'tests/lua/skinning_mock.lua').read_text(encoding='utf-8')
        code=(('unpack=table.unpack\n' if modern else '')+'SOURCE=[====[\n'+source+'\n]====]\n'+mock+'\n'+scenario).encode('utf-8')
        result=loadbuffer(state,code,len(code),b'companion-test',*([None] if modern else []))
        if result==0:
            result=pcall(state,0,1,0,*([0,None] if modern else []))
        size=ctypes.c_size_t()
        pointer=lua.lua_tolstring(state,-1,ctypes.byref(size))
        output=ctypes.string_at(pointer,size.value).decode('utf-8') if pointer else ''
        if result:
            raise AssertionError(output)
        return output
    finally:
        lua.lua_close(state)


class SkinningTests(unittest.TestCase):
    def test_remote_start_reveals_skinner_without_inventing_completed_skins(self):
        run_lua("""
local a,b=Farm(); local c=NewClient('Clara','Skinner',true); Group(a,b,c); Flush()
a:fire('UNIT_SPELLCAST_START','party2','external-start',8613)
assert(a:text('Clara Skinner')); assert(a:text('0 observed casts (incomplete) | Value unknown'))
assert(a.env.SkinningRotationDB.auto.skins==0)
assert(a.env.SkinningRotationDB.history.evening.observed['clara skinner-regional']==nil)
assert(a:text('2 skinners'))
""")

    def test_group_member_target_alias_success_is_counted_once(self):
        run_lua("""
local a,b=Farm(); local c=NewClient('Clara','Skinner',true); Group(a,b,c); Flush()
a.world.target=c; a.world.mouseover=c; a.world.nameplate1=c
for _,u in ipairs({'target','mouseover','nameplate1','party2'}) do
    a:fire('UNIT_SPELLCAST_SUCCEEDED',u,'alias-cast',8613)
    assert(a:text('Clara Skinner'))
end
assert(a:text('Clara Skinner')); assert(a:text('1 observed casts (incomplete) | Value unknown'))
assert(a.env.SkinningRotationDB.history.evening.observed['clara skinner-regional']==1)
""")

    def test_poll_discovers_cast_when_no_remote_event_arrives(self):
        run_lua("""
local a,b=Farm(); local c=NewClient('Clara','Skinner',true); Group(a,b,c); Flush()
a.env.UnitCastingInfo=function(u)
    if u=='party2' then return 'Skinning','Skinning',1,10,20,true,'poll-cast',false,8613 end
end
Tick(.5); assert(a:text('Clara Skinner')); Tick(.5)
assert(a.env.SkinningRotationDB.history.evening.observed['clara skinner-regional']==nil)
""")

    def test_poll_matches_client_localized_skinning_name_without_spell_id(self):
        run_lua("""
local a,b=Farm(); local c=NewClient('Clara','Skinner',true); Group(a,b,c); Flush()
a.env.C_Spell={GetSpellName=function(id) assert(id==8613); return 'Depouillage' end}
a.env.UnitCastingInfo=function(u) if u=='party2' then return 'Depouillage' end end
Tick(.5); assert(a:text('Clara Skinner'))
""")

    def test_channel_start_and_channel_poll_reveal_raid_members(self):
        run_lua("""
local a=NewClient('Ada','Skinner',true); local b=NewClient('Bob','Skinner',true)
local c=NewClient('Clara','Skinner',true); a.raidGroup=true; Group(a,b,c); a:load()
a:fire('UNIT_SPELLCAST_CHANNEL_START','raid2','channel-start',8613)
assert(a:text('Bob Skinner')); assert(not a:text('Clara Skinner'))
a.env.UnitChannelInfo=function(u) if u=='raid3' then return 'Skinning','Skinning',1,10,20,true,false,8613 end end
Tick(.5); assert(a:text('Clara Skinner'))
""")

    def test_secret_and_failing_cast_queries_are_ignored(self):
        run_lua("""
local a,b=Farm(); local c=NewClient('Clara','Skinner',true); Group(a,b,c); Flush()
a.env.issecretvalue=function(v) return v=='restricted' or v==999 end
a.env.UnitCastingInfo=function(u) if u=='party2' then return 'restricted',nil,nil,nil,nil,nil,nil,nil,8613 end end
a.env.UnitChannelInfo=function() error('restricted API') end
Tick(.5); assert(not a:text('Clara Skinner'))
a.env.UnitCastingInfo=function(u) if u=='party2' then return 'Skinning',nil,nil,nil,nil,nil,nil,nil,999 end end
Tick(.5); assert(not a:text('Clara Skinner'))
a:fire('UNIT_SPELLCAST_START','restricted','cast',8613)
a:fire('UNIT_SPELLCAST_SUCCEEDED','party2','cast',999)
assert(not a:text('Clara Skinner'))
""")

    def test_unrelated_casts_and_nonmembers_do_not_confirm_skinning(self):
        run_lua("""
local a,b=Farm(); local c=NewClient('Clara','Skinner',true); Group(a,b,c); Flush()
a.env.C_Spell={GetSpellName=function() return 'Skinning' end}
a.env.UnitCastingInfo=function(u) if u=='party2' then return 'Mining',nil,nil,nil,nil,nil,nil,nil,2575 end end
a.world.target=NewClient('Out','Sider',true)
a:fire('UNIT_SPELLCAST_START','party2','not-skinning',2575)
a:fire('UNIT_SPELLCAST_START','target','outsider',8613)
a:fire('UNIT_SPELLCAST_SUCCEEDED','target','outsider',8613)
Tick(.5); assert(not a:text('Clara Skinner')); assert(not a:text('Out Sider'))
""")

    def test_observed_skinner_with_unknown_addon_profession_keeps_observed_label(self):
        run_lua("""
local a,b,c=Farm(); c.env.GetProfessions=nil; c:command('sync'); Flush()
a:fire('UNIT_SPELLCAST_START','party2','start',8613)
assert(a:text('Cy Observer')); assert(a:text('0 observed casts (incomplete) | Value unknown'))
assert(a:text('2 skinners'))
""")


    def test_options_button_edits_and_saves_sound_without_commands(self):
        run_lua("""
local a=Farm()
local button
for _,w in ipairs(a.widgets) do if w.text=='Options' then button=w end end
assert(button and button.scripts.OnClick); button.scripts.OnClick()
local frame=a.env.SkinningRotationOptionsFrame; assert(frame:IsShown())
local c=frame.controls; c.corpseSound:SetChecked(false); c.save.scripts.OnClick()
assert(not frame:IsShown() and a.env.SkinningRotationDB.corpseSound==false)
local b=NewClient('Ada','Skinner',true); b:load(a.env.SkinningRotationDB)
b:command('options'); assert(not b.env.SkinningRotationOptionsFrame.controls.corpseSound:GetChecked())
""")

    def test_options_cancel_and_close_discard_draft_on_reopen(self):
        run_lua("""
local a=Farm(); a:command('options')
local f=a.env.SkinningRotationOptionsFrame; local c=f.controls
c.corpseSound:SetChecked(false); c.width:SetText('800'); c.cancel.scripts.OnClick()
assert(a.env.SkinningRotationDB.corpseSound and a.env.SkinningRotationFrame:GetWidth()==460)
a:command('options'); assert(c.corpseSound:GetChecked() and c.width:GetText()=='460')
c.corpseSound:SetChecked(false); c.close.scripts.OnClick(); a:command('options')
assert(c.corpseSound:GetChecked())
""")

    def test_options_invalid_draft_is_atomic_and_stays_open(self):
        run_lua("""
local a=Farm(); a:command('options')
local f=a.env.SkinningRotationOptionsFrame; local c=f.controls; local db=a.env.SkinningRotationDB
c.corpseSound:SetChecked(false); c.width:SetText('1201'); c.save.scripts.OnClick()
assert(f:IsShown() and db.corpseSound==true and a.env.SkinningRotationFrame:GetWidth()==460)
c.width:SetText('460'); c.tsmSource:SetText('dbmarket|injected'); c.save.scripts.OnClick()
assert(f:IsShown() and db.corpseSound==true and db.valuation.tsmSource=='dbmarket')
c.tsmSource:SetText(string.rep('x',65)); c.save.scripts.OnClick(); assert(f:IsShown() and db.corpseSound)
c.tsmSource:SetText('dbmarket'); c.height:SetText('240.5'); c.save.scripts.OnClick(); assert(f:IsShown() and db.corpseSound)
""")

    def test_options_price_change_revalues_history_without_erasing_materials(self):
        run_lua("""
local a=Farm(); SkinLoot(a,2318,2); local db=a.env.SkinningRotationDB
local skins=db.history.evening.skins
a:command('options'); local c=a.env.SkinningRotationOptionsFrame.controls
c.source:SetValue('auctionator'); c.tsmSource:SetText(' dbminbuyout '); c.save.scripts.OnClick()
assert(db.valuation.source=='auctionator' and db.valuation.tsmSource=='dbminbuyout')
assert(Value(a)==1800 and db.history.evening.skins==skins)
a:command('options'); c.source:SetValue('tsm'); c.save.scripts.OnClick()
assert(Value(a)==3500 and a.lastPriceSource=='dbminbuyout')
""")

    def test_options_manual_partner_validation_and_pause_are_preserved(self):
        run_lua("""
local a=Farm(); a:command('options'); local f=a.env.SkinningRotationOptionsFrame
local c=f.controls; local db=a.env.SkinningRotationDB
c.mode:SetValue('manual'); c.partner:SetText('Ada Skinner'); c.save.scripts.OnClick()
assert(f:IsShown() and db.mode=='auto')
c.partner:SetText(''); c.save.scripts.OnClick(); assert(f:IsShown() and db.mode=='auto')
c.partner:SetText('Bob Skinner'); c.paused:SetChecked(true); c.save.scripts.OnClick()
assert(db.mode=='manual' and db.manual.partner=='bob skinner-regional' and db.paused)
a:command('options'); c.mode:SetValue('auto'); c.paused:SetChecked(false); c.save.scripts.OnClick()
assert(db.mode=='auto' and not db.paused)
""")

    def test_options_visual_controls_clear_icons_and_keep_other_clients_unchanged(self):
        run_lua("""
local a,b=Farm(); local body=Corpse(a,'nameplate1')
local plate=a.env.CreateFrame('Frame'); a.nameplates={{namePlateUnitToken='nameplate1'}}
a.env.C_NamePlate.GetNamePlateForUnit=function() return plate end
local icon; local original=plate.CreateTexture
plate.CreateTexture=function(self,...) icon=original(self,...); return icon end
a:command('corpse'); assert(icon and icon:IsShown())
a:command('options'); local c=a.env.SkinningRotationOptionsFrame.controls
c.corpseAlerts:SetChecked(false); c.corpseGlow:SetChecked(false)
c.hideCorpseCombat:SetChecked(false); c.minimapShown:SetChecked(false); c.save.scripts.OnClick()
local db=a.env.SkinningRotationDB
assert(not db.corpseAlerts and not db.corpseGlow and not db.hideCorpseCombat)
assert(not icon:IsShown() and not a.env.SkinningRotationMinimapButton:IsShown())
assert(b.env.SkinningRotationDB.corpseAlerts and b.env.SkinningRotationDB.corpseGlow)
""")

    def test_options_defaults_only_reset_main_window_and_preserve_history(self):
        run_lua("""
local a=Farm(); SkinLoot(a,2318,2)
local db=a.env.SkinningRotationDB; local skins=db.history.evening.skins
a:command('options'); local c=a.env.SkinningRotationOptionsFrame.controls
c.width:SetText('700'); c.height:SetText('500'); c.save.scripts.OnClick()
assert(a.env.SkinningRotationFrame:GetWidth()==700 and a.env.SkinningRotationFrame:GetHeight()==500)
a:command('options'); c.defaults.scripts.OnClick(); c.save.scripts.OnClick()
assert(a.env.SkinningRotationFrame:GetWidth()==460 and a.env.SkinningRotationFrame:GetHeight()==340)
assert(db.pos==nil and db.history.evening.skins==skins and Value(a)==3500)
""")

    def test_options_skin_detection_override_and_automatic_restore(self):
        run_lua("""
local a=NewClient('Ada','Skinner',false); a:load()
a:command('options'); local c=a.env.SkinningRotationOptionsFrame.controls
c.skin:SetValue('yes'); c.save.scripts.OnClick(); assert(a.env.SkinningRotationDB.skinOverride==true)
a:command('options'); c.skin:SetValue('no'); c.save.scripts.OnClick(); assert(a.env.SkinningRotationDB.skinOverride==false)
a:command('options'); c.skin:SetValue('auto'); c.save.scripts.OnClick(); assert(a.env.SkinningRotationDB.skinOverride==nil)
""")

    def test_options_do_not_bypass_active_chat_lockdown(self):
        run_lua("""
local a=Farm(); a.locked=true
local before=a.sendAttempts or 0
a:command('options'); local c=a.env.SkinningRotationOptionsFrame.controls
c.corpseSound:SetChecked(false); c.save.scripts.OnClick()
assert((a.sendAttempts or 0)==before and a.env.SkinningRotationDB.corpseSound==false)
a:command('options'); c.sync.scripts.OnClick(); assert((a.sendAttempts or 0)==before)
""")

    def test_sessions_new_evening_button_keeps_previous_runs(self):
        run_lua("""
local a=Farm(); a.instanceType='party'; a.instanceName='Dungeon'; a.instanceID=12
a:fire('PLAYER_ENTERING_WORLD'); SkinLoot(a,2318,1); local db=a.env.SkinningRotationDB
local previous=db.history.runs[1]; local b
for _,w in ipairs(a.widgets) do if w.text=='New evening' then b=w end end
assert(b); b.scripts.OnClick()
assert(db.history.evening.skins==0 and db.history.runs[1]==previous and previous.skins==1)
""")

    def test_ready_nameplate_icon_is_removed_with_loot_or_alerts_disabled(self):
        run_lua("""
local a=Farm(); local body=Corpse(a,'nameplate1')
local plate=a.env.CreateFrame('Frame'); a.nameplates={{namePlateUnitToken='nameplate1'}}
a.env.C_NamePlate.GetNamePlateForUnit=function() return plate end
local icon; local original=plate.CreateTexture
plate.CreateTexture=function(self,...) icon=original(self,...); return icon end
a:command('corpse'); assert(icon and icon:IsShown())
body.hasLoot=true; a:command('corpse'); assert(not icon:IsShown())
body.hasLoot=false; a:command('corpse'); assert(icon:IsShown())
a:command('alerts off'); assert(not icon:IsShown())
""")

    def test_instance_runs_and_evening_survive_rotation_resets_and_reload(self):
        run_lua("""
local a,b=Farm(); a.instanceType='party'; a.instanceName='Dungeon One'; a.instanceID=12
a:fire('PLAYER_ENTERING_WORLD'); SkinLoot(a,2318,2)
local h=a.env.SkinningRotationDB.history; assert(#h.runs==1 and h.current.skins==1)
a:fire('PLAYER_ENTERING_WORLD'); assert(#h.runs==1)
a:command('reset'); assert(h.evening.skins==1 and h.current.skins==1)
a.instanceType='none'; a:fire('PLAYER_ENTERING_WORLD'); SkinLoot(a,2318,1)
a.instanceType='raid'; a.instanceName='Raid Two'; a.instanceID=13; a:fire('PLAYER_ENTERING_WORLD'); SkinLoot(a,2318,3)
assert(#h.runs==2 and h.evening.skins==3 and h.current.skins==1)
a:command('sessions'); assert(a:text('Evening | 3 skins | 1g 05s 00c')); assert(a:text('Dungeon One | 1 skins | 0g 35s 00c'))
local c=NewClient('Ada','Skinner',true); c.instanceType='raid'; c.instanceName='Raid Two'; c.instanceID=13; c:load(a.env.SkinningRotationDB)
assert(#h.runs==2); SkinLoot(c,2318,1); assert(h.runs[2].skins==2)
c:command('evening new'); assert(h.evening.skins==0 and #h.runs==3)
""")

    def test_non_addon_skinners_observed_without_inventing_value_or_rotation(self):
        run_lua("""
local a,b=Farm(); local c=NewClient('Clara','Skinner',true); Group(a,b,c); Flush()
a:fire('UNIT_SPELLCAST_SUCCEEDED','party2','external1',8613)
a:fire('UNIT_SPELLCAST_SUCCEEDED','party2','external1',8613)
assert(a:text('Clara Skinner')); assert(a:text('1 observed casts (incomplete) | Value unknown'))
assert(a.env.SkinningRotationDB.history.evening.observed['clara skinner-regional']==1)
assert(a:text('2 skinners'))
a:command('skinner Bob Skinner'); assert(a.env.SkinningRotationDB.knownSkinners['bob skinner-regional'])
""")

    def test_leftover_loot_and_unknown_loot_never_trigger_popup(self):
        run_lua("""
local a=Farm(); local body=Corpse(a); body.hasLoot=true; a:command('corpse')
assert(not a.env.SkinningRotationCorpseAlert:IsShown() and a.sounds==0)
body.hasLoot=false; a.lootUnknown=true; a:command('corpse'); assert(a.sounds==0)
a.lootUnknown=false; a:command('corpse'); assert(a.sounds==1)
body.hasLoot=true; a:command('sync'); assert(not a.env.SkinningRotationCorpseAlert:IsShown())
""")

    def test_missing_or_restricted_loot_readiness_fails_closed(self):
        run_lua("""
local a=Farm(); Corpse(a); a.env.CanLootUnit=nil; a:command('corpse'); assert(a.sounds==0)
a.env.CanLootUnit=function() error('restricted') end; a:command('corpse'); assert(a.sounds==0)
a.env.CanLootUnit=function() return {restricted=true} end; a:command('corpse'); assert(a.sounds==0)
""")

    def test_remote_report_requires_local_ready_confirmation(self):
        run_lua("""
local a,b=Farm(); Corpse(b); b:command('corpse'); Flush(); assert(a.sounds==0)
assert(not a.env.SkinningRotationCorpseAlert:IsShown())
local body=Corpse(a); body.hasLoot=true; a:command('corpse'); assert(a.sounds==0)
body.hasLoot=false; a:command('corpse'); assert(a.sounds==1)
""")

    def test_combat_and_red_skill_gate(self):
        run_lua("""
local a=Farm(); local body=Corpse(a); body.lines={{leftText='Skinnable',leftColor={r=1,g=0,b=0}}}
a:command('corpse'); assert(a.sounds==0)
body.lines=nil; a.combat=true; a:command('corpse'); assert(a.sounds==0)
a:command('hidecombat off'); a:command('corpse'); assert(a.sounds==1)
""")

    def test_evening_revalues_unpriced_items_and_pause_still_records_actual_skin(self):
        run_lua("""
local a=Farm(); a.tsmPrice=nil; a:command('pause'); SkinLoot(a,2318,2)
local h=a.env.SkinningRotationDB.history; assert(h.evening.skins==1)
a:command('sessions'); assert(a:text('2 unpriced'))
a.tsmPrice=1750; a:command('sessions'); assert(a:text('0g 35s 00c'))
""")

    def test_raid_discovers_skinners_across_all_forty_slots(self):
        run_lua("""
local members={}
for i=1,40 do members[i]=NewClient('Raider'..i,'Skinner',i==1 or i==37); members[i].raidGroup=true; members[i].realmRestricted=true end
Group(unpack(members)); local a,b=members[1],members[37]; a:load(); b:load(); Flush(); Tick()
assert(a:text('Raider37 Skinner')); assert(b:text('Raider1 Skinner')); assert(a:text('2/2 reporting'))
for _,packet in ipairs(BUS) do assert(packet.ch=='RAID') end
SkinLoot(b,2318,2); Flush(); assert(a:text('Value 0g 35s 00c'))
 a:command('comm'); local found=false
 for _,line in ipairs(a.logs) do if line:find('channel=RAID',1,true) then found=true end end
 assert(found)
""")

    def test_instance_raid_uses_instance_chat_and_rotates_between_skinners(self):
        run_lua("""
local a=NewClient('Ada','Skinner',true); local b=NewClient('Bob','Skinner',true)
a.raidGroup=true; b.raidGroup=true; a.instanceGroup=true; b.instanceGroup=true
Group(a,b); a:load(); b:load(); Flush(); Tick(); assert(a:text('2/2 reporting'))
Flush(); a:command('sync'); assert(#BUS>0); for _,p in ipairs(BUS) do assert(p.ch=='INSTANCE_CHAT') end
Flush(); a:command('mark'); Flush(); assert(b:text('YOUR TURN'))
""")

    def test_raid_keeps_counters_and_automatically_resumes_after_lockdown(self):
        run_lua("""
local a=NewClient('Ada','Skinner',true); local b=NewClient('Bob','Skinner',true)
a.raidGroup=true; b.raidGroup=true; a.instanceGroup=true; b.instanceGroup=true
Group(a,b); a:load(); b:load(); Flush(); Tick(); SkinLoot(a,2318,2); Flush()
local epoch=a.env.SkinningRotationDB.auto.epoch
a.locked=true; b.locked=true; Tick(25); SkinLoot(a,2318,1)
assert(Value(a)==5250 and a.env.SkinningRotationDB.auto.skins==2)
assert(a.env.SkinningRotationDB.auto.epoch==epoch and #BUS==0)
a.locked=false; b.locked=false; Tick()
assert(a.env.SkinningRotationDB.auto.epoch==epoch)
assert(b:text('Value 0g 52s 50c')); assert(a:text('2/2 reporting')); assert(not a:text('SYNC BLOCKED'))
""")

    def test_value_labels_are_separate_single_line_widgets_at_compact_size(self):
        run_lua("""
local a=Farm(); SkinLoot(a,2318,3); a.env.SkinningRotationFrame:SetSize(340,240)
local rowValue,summary,counts
for _,w in ipairs(a.widgets) do
    if type(w.text)=='string' and w.text:find('Value 0g 52s 50c',1,true) then rowValue=w end
    if type(w.text)=='string' and w.text:find('Skin value: 0g 52s 50c',1,true) then summary=w end
    if type(w.text)=='string' and w.text:find('AUTO | ',1,true) then counts=w end
end
assert(rowValue and summary and counts and rowValue~=summary and summary~=counts)
assert(not rowValue.text:find('\\n',1,true) and not summary.text:find('\\n',1,true))
assert(rowValue:GetHeight()==16 and summary:GetHeight()==16)
assert(summary.point[5]==69 and counts.point[5]==86)
assert(summary.point[5]>61)
a.env.SkinningRotationFrame:SetSize(700,500)
assert(summary.point[5]==41 and counts.point[5]==58)
""")

    def test_zero_and_missing_prices_remain_visible_without_a_multiline_label(self):
        run_lua("""
local a=Farm(); assert(a:text('Skin value: 0g 00s 00c')); assert(a:text('Value 0g 00s 00c'))
a.tsmPrice=nil; SkinLoot(a,2318,2)
assert(a:text('Skin value: 0g 00s 00c + ? (2 unpriced)'))
assert(a:text('Value 0g 00s 00c + ?'))
a:command('value'); assert(a.logs[#a.logs]:find('unpriced units: 2',1,true))
""")

    def test_corpse_report_warns_only_the_players_turn_and_preserves_totals(self):
        run_lua("""
local a,b=Farm(); Corpse(a); Corpse(b); a:command('corpse'); b:command('corpse'); Flush()
assert(a.env.SkinningRotationCorpseAlert:IsShown()); assert(a.sounds==1 and b.sounds==0)
assert(a:text('UNSKINNED CORPSE - YOUR TURN'))
assert(b:text("CORPSE SEEN - Ada Skinner'S TURN"))
assert(a.env.SkinningRotationDB.auto.skins==0 and Value(a)==0)
a:command('mark'); Flush(); assert(b.sounds==0)
Corpse(b,'mouseover','Creature-0-1-2-3-1234-000002'); b:command('corpse'); assert(b.sounds==1)
""")

    def test_completed_skin_clears_alerts_and_rejects_delayed_old_corpse_reports(self):
        run_lua("""
local a,b=Farm(); Corpse(b); b:command('corpse'); Flush()
a:fire('UNIT_SPELLCAST_SUCCEEDED','player','completed',8613); Flush()
assert(not b.env.SkinningRotationCorpseAlert:IsShown() and b.sounds==0)
b:command('corpse'); assert(b.sounds==0)
local packet='C|'..string.format('%.0f',b.env.SkinningRotationDB.auto.epoch)..'|Creature-0-1-2-3-1234-000001'
b:fire('CHAT_MSG_ADDON','SkinRotation3',packet,'PARTY','Ada Skinner')
assert(not b.env.SkinningRotationCorpseAlert:IsShown())
""")

    def test_corpse_tooltip_is_required_and_alive_or_player_units_are_rejected(self):
        run_lua("""
local a=Farm(); local body=Corpse(a); body.skinnable=false; a:command('corpse')
assert(not a.env.SkinningRotationCorpseAlert:IsShown())
body.skinnable=true; body.dead=false; a:command('corpse'); assert(a.sounds==0)
body.dead=true; body.player=true; a:command('corpse'); assert(a.sounds==0)
body.player=false; a:command('corpse'); assert(a.sounds==1)
""")

    def test_nameplate_corpse_is_detected_without_mouseover(self):
        run_lua("local a=Farm(); Corpse(a,'nameplate1'); a.nameplates={{namePlateUnitToken='nameplate1'}}; a:command('corpse'); assert(a.sounds==1); assert(a.env.SkinningRotationCorpseAlert:IsShown())")

    def test_visible_legacy_tooltip_must_belong_to_the_same_corpse(self):
        run_lua("""
local a=Farm(); Corpse(a); a.env.C_TooltipInfo=nil
a.env.GameTooltip.GetUnit=function() return 'corpse','target' end
a.env.GameTooltip.NumLines=function() return 2 end
a.env.GameTooltipTextLeft2={GetText=function() return 'Skinnable' end}
a:command('corpse'); assert(a.sounds==0)
a.env.GameTooltip.GetUnit=function() return 'corpse','mouseover' end
a:command('corpse'); assert(a.sounds==1)
""")

    def test_corpse_alert_remains_visible_when_main_window_is_hidden(self):
        run_lua("local a=Farm(); a:command('hide'); Corpse(a,'target'); a:command('corpse'); assert(not a.env.SkinningRotationFrame:IsShown()); assert(a.env.SkinningRotationCorpseAlert:IsShown())")

    def test_manual_mode_does_not_accept_remote_corpse_observations(self):
        run_lua("local a,b=Farm(); a:command('manual Bob'); Flush(); Corpse(b); b:command('corpse'); Flush(); assert(not a.env.SkinningRotationCorpseAlert:IsShown())")

    def test_remote_corpse_observation_expires_after_six_seconds(self):
        run_lua("local a,b=Farm(); Corpse(b); b:command('corpse'); Flush(); b.world={}; NOW=NOW+7; a:command('sync'); assert(not a.env.SkinningRotationCorpseAlert:IsShown())")

    def test_sound_deduplication_and_global_cooldown(self):
        run_lua("""
local a=Farm(); local body=Corpse(a); a:command('corpse'); assert(a.sounds==1)
for i=1,4 do NOW=NOW+3; a:command('corpse'); Flush() end
assert(a.sounds==1)
body.guid='Creature-0-1-2-3-1234-000002'; a:command('corpse'); assert(a.sounds==2)
body.guid='Creature-0-1-2-3-1234-000003'; a:command('corpse'); assert(a.sounds==2)
""")

    def test_corpse_alerts_and_sound_can_be_disabled_and_persisted(self):
        run_lua("""
local a=Farm(); a:command('sound off'); Corpse(a); a:command('corpse')
assert(a.sounds==0 and a.env.SkinningRotationCorpseAlert:IsShown())
a:command('alerts off'); assert(not a.env.SkinningRotationCorpseAlert:IsShown())
local b=NewClient('Ada','Skinner',true); b:load(a.env.SkinningRotationDB); Corpse(b); b:command('corpse')
assert(b.sounds==0 and not b.env.SkinningRotationCorpseAlert:IsShown())
b:command('alerts on'); b:command('sound on'); b:command('corpse'); assert(b.sounds==1)
""")

    def test_corpse_sound_is_suppressed_for_paused_dead_or_unsynced_player(self):
        run_lua("""
local a=Farm(); Corpse(a); a:command('pause'); a:command('corpse'); assert(a.sounds==0)
a.dead=true; a:command('resume'); a:command('corpse'); assert(a.sounds==0)
a.dead=false; a.locked=true; a:command('corpse'); assert(a.sounds==0)
a.locked=false; a:command('sync'); assert(a.sounds==1)
""")

    def test_unsafe_or_restricted_tooltip_and_guid_values_are_ignored(self):
        run_lua("""
local a=Farm(); local body=Corpse(a); a.env.issecretvalue=function(v) return v=='protected' end
body.guid='protected'; a:command('corpse'); assert(a.sounds==0)
body.guid='Creature-0-1-2-3-1234-000001'; body.lines={{leftText='protected'}}
a:command('corpse'); assert(a.sounds==0)
a.env.issecrettable=function(v) return type(v)=='table' and v.restricted==true end
body.lines={restricted=true,{leftText='Skinnable'}}; a:command('corpse'); assert(a.sounds==0)
a.env.C_TooltipInfo.GetUnit=function() error('restricted') end; a:command('corpse'); assert(a.sounds==0)
""")

    def test_forged_stale_and_non_group_corpse_packets_are_rejected(self):
        run_lua("""
local a,b=Farm(); local epoch=a.env.SkinningRotationDB.auto.epoch
local packet='C|'..string.format('%.0f',epoch)..'|Creature-0-1-2-3-1234-000001'
a:fire('CHAT_MSG_ADDON','SkinRotation3',packet,'PARTY','Intruder Person'); assert(a.sounds==0)
a:fire('CHAT_MSG_ADDON','SkinRotation3','C|1|Creature-0-1-2-3-1234-000001','PARTY','Bob Skinner'); assert(a.sounds==0)
a:fire('CHAT_MSG_ADDON','SkinRotation3','C|'..string.format('%.0f',epoch)..'|Player-1-ABC','PARTY','Bob Skinner'); assert(a.sounds==0)
NOW=NOW+20; a:fire('CHAT_MSG_ADDON','SkinRotation3',packet,'PARTY','Bob Skinner'); assert(a.sounds==0)
""")

    def test_localization_and_color_codes_are_supported_without_type_guessing(self):
        run_lua("local a=Farm(); a.env.UNIT_SKINNABLE_LEATHER='Haeutbar'; local body=Corpse(a); body.lines={{leftText='|cffffaa00Haeutbar|r'}}; a:command('corpse'); assert(a.sounds==1)")

    def test_corpse_reports_are_rate_limited_and_respect_communication_lockdown(self):
        run_lua("""
local a=Farm(); Flush(); Corpse(a); a:command('corpse'); assert(#BUS==1)
a:command('corpse'); a:command('corpse'); assert(#BUS==1)
Flush(); a.locked=true; NOW=NOW+3; a:command('corpse'); assert(#BUS==0)
""")

    def test_corpse_reports_do_not_survive_group_leave_or_session_reset(self):
        run_lua("local a,b=Farm(); Corpse(b); b:command('corpse'); Flush(); a.members={a}; a:fire('GROUP_ROSTER_UPDATE'); assert(not a.env.SkinningRotationCorpseAlert:IsShown()); a:command('reset'); assert(not a.env.SkinningRotationCorpseAlert:IsShown())")

    def test_drag_resize_persists_dimensions_and_wraps_controls(self):
        run_lua("""
local a=Farm(); local e=a.env; local panel=e.SkinningRotationFrame
local grip=e.SkinningRotationResizeGrip
grip.scripts.OnMouseDown(grip,'RightButton'); assert(panel.sizing==nil)
grip.scripts.OnMouseDown(grip,'LeftButton'); assert(panel.sizing=='BOTTOMRIGHT')
panel:SetSize(360,260); grip.scripts.OnMouseUp(grip,'LeftButton')
assert(panel.sizing==nil); assert(e.SkinningRotationDB.size.width==360)
local skip,price
for _,w in ipairs(a.widgets) do
    if w.text=='Skip' then skip=w elseif w.text=='Price: TSM' then price=w end
end
assert(skip.point[5]==38 and price.point[5]==10)
local saved=e.SkinningRotationDB; local b=NewClient('Ada','Skinner',true); b:load(saved)
assert(b.env.SkinningRotationFrame:GetWidth()==360)
assert(b.env.SkinningRotationFrame:GetHeight()==260)
panel:SetSize(800,500); assert(skip.point[5]==10)
assert(e.SkinningRotationDB.size.width==800)
""")

    def test_resize_limits_and_home_recover_window_without_resetting_session(self):
        run_lua("""
local a=Farm(); SkinLoot(a,2318,2); local panel=a.env.SkinningRotationFrame
panel:SetSize(10,10); assert(panel:GetWidth()==340 and panel:GetHeight()==240)
panel:SetSize(2000,2000); assert(panel:GetWidth()==1200 and panel:GetHeight()==900)
a:command('home'); assert(panel:GetWidth()==460 and panel:GetHeight()==340)
assert(Value(a)==3500 and a.env.SkinningRotationDB.auto.skins==1)
""")

    def test_invalid_saved_ui_settings_are_sanitized(self):
        run_lua("""
local a=NewClient('Ada','Skinner',true)
a:load({size={width='broken',height=0/0},minimap={angle='broken'}})
assert(a.env.SkinningRotationFrame:GetWidth()==460)
assert(a.env.SkinningRotationFrame:GetHeight()==340)
assert(a.env.SkinningRotationDB.minimap.angle==225)
""")

    def test_minimap_click_drag_visibility_and_reload(self):
        run_lua("""
local a=Farm(); SkinLoot(a,2318,2); local e=a.env
local icon=e.SkinningRotationMinimapButton; local panel=e.SkinningRotationFrame
assert(icon:IsShown() and panel:IsShown())
icon.scripts.OnClick(icon,'LeftButton'); assert(not panel:IsShown() and e.SkinningRotationDB.hidden)
icon.scripts.OnClick(icon,'LeftButton'); assert(panel:IsShown())
icon.scripts.OnDragStart(icon); icon.scripts.OnUpdate(icon)
assert(e.SkinningRotationDB.minimap.angle==0)
icon.scripts.OnDragStop(icon); assert(icon.scripts.OnUpdate==nil)
a:command('minimap hide'); assert(not icon:IsShown())
local b=NewClient('Ada','Skinner',true); b:load(e.SkinningRotationDB)
assert(not b.env.SkinningRotationMinimapButton:IsShown())
assert(b.env.SkinningRotationDB.minimap.angle==0)
b:command('minimap show'); assert(b.env.SkinningRotationMinimapButton:IsShown())
panel:SetSize(700,500); icon.scripts.OnClick(icon,'RightButton')
assert(panel:GetWidth()==460 and panel:GetHeight()==340)
assert(Value(a)==3500)
""")

    def test_missing_minimap_does_not_prevent_loading(self):
        run_lua("local a=NewClient('Ada','Skinner',true); a.env.Minimap=nil; a:load(); a:command('minimap show'); assert(a:text('YOUR TURN'))")

    def test_discovery_and_round_robin(self):
        run_lua("local a,b,n=Farm(); assert(a:text('YOUR TURN')); assert(b:text('WAIT - Ada Skinner')); assert(not a:text('Cy Observer')); a:fire('UNIT_SPELLCAST_SUCCEEDED','player','cast-1',8613); Flush(); assert(b:text('YOUR TURN')); assert(a:text('WAIT - Bob Skinner')); b:fire('UNIT_SPELLCAST_SUCCEEDED','player','cast-2',8613); Flush(); assert(a:text('YOUR TURN')); assert(n.env.SkinningRotationDB.auto.skins==0)")

    def test_only_skinning_materials_are_shared_as_value(self):
        run_lua("local a,b,n=Farm(); SkinLoot(a,2318,3); n.money=n.money+20000; n:fire('PLAYER_MONEY'); Flush(); assert(Value(a)==5250); assert(b:text('Value 0g 52s 50c')); assert(b:text('Skin value: 0g 52s 50c'))")

    def test_spending_does_not_reduce_gross_income_or_get_recounted(self):
        run_lua("local a=Farm(); a.money=a.money+200; a:fire('PLAYER_MONEY'); a.money=a.money-80; a:fire('PLAYER_MONEY'); a:fire('PLAYER_MONEY'); Tick(); assert(Value(a)==0); assert(next(a.env.SkinningRotationDB.valuation.items)==nil)")

    def test_nonaddon_member_is_hidden_until_skinning_is_confirmed(self):
        run_lua("local a=NewClient('Ada','Skinner',true); local x=NewClient('Other','Player',true); Group(a,x); a:load(); Tick(); assert(not a:text('Other Player')); assert(a:text('1 skinners')); assert(a:text('1/1 reporting')); x:load(); Flush(); Tick(); assert(a:text('Other Player')); assert(a:text('2/2 reporting'))")

    def test_offline_unknown_and_confirmed_non_skinners_are_hidden(self):
        run_lua("""
local a,b,n=Farm(); assert(a:text('Bob Skinner')); assert(not a:text('Cy Observer'))
b.online=false; a:fire('GROUP_ROSTER_UPDATE'); assert(not a:text('Bob Skinner')); assert(a:text('1/1 reporting'))
b.online=true; a:fire('GROUP_ROSTER_UPDATE'); assert(a:text('Bob Skinner'))
b.skin=false; b:fire('SKILL_LINES_CHANGED'); Flush(); assert(not a:text('Bob Skinner'))
assert(a:text('1/1 reporting'))
""")

    def test_stale_confirmed_skinner_remains_visible_with_warning(self):
        run_lua("local a,b=Farm(); NOW=NOW+20; a:command('sync'); assert(a:text('Bob Skinner')); assert(a:text('addon stale')); assert(a:text('STALE SYNC - WAIT'))")

    def test_unknown_offline_member_is_hidden_even_during_sync_block(self):
        run_lua("local a=NewClient('Dia','Bow',true); local b=NewClient('Draco','Shamy',false); b.online=false; Group(a,b); a.locked=true; a:load(); a:command('sync'); assert(a:text('SYNC BLOCKED')); assert(not a:text('Draco Shamy')); assert(a:text('1/1 reporting'))")

    def test_duplicate_cast_and_unrelated_spell_are_ignored(self):
        run_lua("local a=Farm(); a:fire('UNIT_SPELLCAST_SUCCEEDED','player','same',8613); a:fire('UNIT_SPELLCAST_SUCCEEDED','player','same',8613); a:fire('UNIT_SPELLCAST_SUCCEEDED','player','other',75); assert(a.env.SkinningRotationDB.auto.skins==1)")

    def test_leave_freezes_gold_and_new_group_resets(self):
        run_lua("local a,b,n=Farm(); SkinLoot(a,2318,2); a.members={a}; a:fire('GROUP_ROSTER_UPDATE'); SkinLoot(a,2318,1); assert(Value(a)==5250); assert(a.env.SkinningRotationDB.history.evening.skins==2); local x=NewClient('New','Member',true); Group(a,x); assert(Value(a)==0)")

    def test_reload_preserves_group_totals_without_wallet_recount(self):
        run_lua("local a,b,n=Farm(); SkinLoot(a,2318,2); local saved=a.env.SkinningRotationDB; local c=NewClient('Ada','Skinner',true); c.money=a.money; c.members={c,b,n}; c:load(saved); assert(Value(c)==3500); c:fire('PLAYER_MONEY'); assert(Value(c)==3500)")

    def test_reset_syncs_all_rotation_and_gold_counters(self):
        run_lua("local a,b,n=Farm(); SkinLoot(a,2318,2); Flush(); a:command('reset'); Flush(); assert(Value(a)==0); assert(b.env.SkinningRotationDB.auto.epoch==a.env.SkinningRotationDB.auto.epoch); assert(b.env.SkinningRotationDB.auto.skins==0)")

    def test_restricted_comms_are_visible_and_do_not_send(self):
        run_lua("local a,b,n=Farm(); Flush(); a.locked=true; a:command('sync'); assert(a:text('SYNC BLOCKED')); assert(#BUS==0)")

    def test_sender_outside_group_cannot_change_session(self):
        run_lua("local a=Farm(); local epoch=a.env.SkinningRotationDB.auto.epoch; a:fire('CHAT_MSG_ADDON','SkinRotation3','S|9007199254740000|0|0|1|1|0|0|1','PARTY','Intruder Person'); assert(a.env.SkinningRotationDB.auto.epoch==epoch)")

    def test_profession_change_and_pause_update_peers(self):
        run_lua("local a,b,n=Farm(); a.skin=false; a:fire('SKILL_LINES_CHANGED'); Flush(); assert(b:text('1 skinners')); b:command('pause'); Flush(); assert(n:text('0 skinners'))")

    def test_unknown_profession_can_be_explicitly_confirmed(self):
        run_lua("local a=NewClient('Ada','Skinner',true); a.env.GetProfessions=nil; a:load(); assert(a:text('0 skinners')); assert(not a:text('Ada Skinner (you)')); a:command('skin yes'); assert(a:text('Ada Skinner (you)')); assert(a:text('YOUR TURN')); a:command('mark'); assert(a.env.SkinningRotationDB.auto.skins==1)")

    def test_manual_mode_remains_available(self):
        run_lua("local a=NewClient('Ada','Skinner',true); a:load(); a:command('manual Bob'); a:command('other'); assert(a.env.SkinningRotationDB.manual.otherSkins==1)")

    def test_three_skinners_complete_a_round(self):
        run_lua("local a,b,n=Farm(); n.skin=true; n:fire('SKILL_LINES_CHANGED'); Flush(); assert(a:text('3 skinners')); a:command('mark'); Flush(); assert(b:text('YOUR TURN')); b:command('mark'); Flush(); assert(n:text('YOUR TURN')); n:command('mark'); Flush(); assert(a:text('YOUR TURN'))")

    def test_stale_online_skinner_blocks_advice_until_resync(self):
        run_lua("local a,b,n=Farm(); NOW=NOW+20; a:command('sync'); assert(a:text('STALE SYNC - WAIT')); Flush(); b:command('sync'); Flush(); assert(not a:text('STALE SYNC - WAIT'))")

    def test_nonskinner_does_not_consume_turns(self):
        run_lua("local a,b,n=Farm(); n:command('mark'); assert(n.env.SkinningRotationDB.auto.skins==0); assert(a:text('YOUR TURN'))")

    def test_secret_spell_and_money_are_not_inspected(self):
        run_lua("local a=Farm(); a.env.issecretvalue=function(v) return v=='secret' or v==999 end; a:fire('UNIT_SPELLCAST_SUCCEEDED','player','cast','secret'); a.money=999; a:fire('PLAYER_MONEY'); assert(Value(a)==0)")

    def test_outgoing_restriction_is_respected(self):
        run_lua("local a=Farm(); Flush(); a.clientVersion='12.1.0'; a.clientInterface=120100; a.realmRestricted=true; a:command('sync'); assert(a:text('SYNC BLOCKED')); assert(#BUS==0)")

    def test_forever_realm_flag_does_not_hide_fresh_synced_skinners(self):
        run_lua("""
local a=NewClient('Dia','Bow',true); local b=NewClient('Draco','Shamy',true)
a.realmRestricted=true; b.realmRestricted=true; Group(a,b); a:load(); b:load(); Flush(); Tick()
assert(a:text('Draco Shamy')); assert(b:text('Dia Bow')); assert(a:text('2/2 reporting'))
assert(not a:text('SYNC BLOCKED')); SkinLoot(b,2318,2); Flush(); assert(a:text('Value 0g 35s 00c'))
a:command('comm'); local found=false
for _,line in ipairs(a.logs) do if line:find('lockdown=false; realmflag=true',1,true) then found=true end end
assert(found)
""")

    def test_forever_active_lockdown_still_prevents_sending_and_receiving(self):
        run_lua("local a,b=Farm(); a.realmRestricted=true; a.locked=true; Flush(); local attempts=a.sendAttempts; a:command('sync'); assert(a.sendAttempts==attempts); assert(a:text('SYNC BLOCKED')); b:command('skin no'); Flush(); assert(a:text('Bob Skinner'))")

    def test_unknown_build_does_not_use_forever_realm_compatibility(self):
        run_lua("local a=Farm(); Flush(); a.env.GetBuildInfo=nil; a.realmRestricted=true; a:command('sync'); assert(a:text('SYNC BLOCKED')); assert(#BUS==0)")

    def test_secret_error_and_non_boolean_flag_results_block_sends(self):
        run_lua("""
local a=Farm(); Flush(); local attempts=a.sendAttempts
a.env.issecretvalue=function(v) return v=='secret' end
a.env.C_ChatInfo.InChatMessagingLockdown=function() return 'secret' end
a:command('sync'); assert(a.sendAttempts==attempts)
a.env.C_ChatInfo.InChatMessagingLockdown=function() return false end
a.env.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted=function() error('failed') end
a:command('sync'); assert(a.sendAttempts==attempts)
a.env.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted=function() return 0 end
a:command('sync'); assert(a.sendAttempts==attempts)
""")

    def test_api_rejection_is_reported_and_retries_are_delayed(self):
        run_lua("""
local a=Farm(); Flush(); a.realmRestricted=true; a.sendResult=3; a:command('sync')
local attempts=a.sendAttempts; assert(a:text('SYNC BLOCKED')); assert(#BUS==0)
a:command('sync'); assert(a.sendAttempts==attempts)
a:command('comm'); local found=false
for _,line in ipairs(a.logs) do if line:find('API rejected: 3',1,true) then found=true end end
assert(found); a.sendResult=0; NOW=NOW+3; a:command('sync'); assert(a.sendAttempts==attempts+1)
assert(not a:text('SYNC BLOCKED'))
""")

    def test_client_blocked_action_stops_further_sends(self):
        run_lua("local a=Farm(); Flush(); a.blockAction=true; a:command('sync'); local n=a.sendAttempts; a:command('sync'); assert(a.sendAttempts==n and #BUS==0); assert(a:text('SYNC BLOCKED'))")

    def test_prefix_registration_failure_prevents_sending(self):
        run_lua("local a=NewClient('Dia','Bow',true); local b=NewClient('Draco','Shamy',true); Group(a,b); a.env.C_ChatInfo.RegisterAddonMessagePrefix=function() return 3 end; a:load(); assert(a:text('SYNC BLOCKED')); assert(a.sendAttempts==nil)")

    def test_secret_send_result_is_not_compared_or_reported_as_success(self):
        run_lua("local a=Farm(); Flush(); a.env.issecretvalue=function(v) return v=='secret' end; a.env.C_ChatInfo.SendAddonMessage=function() return 'secret' end; a:command('sync'); assert(a:text('SYNC BLOCKED')); assert(#BUS==0); a:command('comm'); local found=false; for _,s in ipairs(a.logs) do if s:find('API rejected: secret',1,true) then found=true end end; assert(found)")

    def test_missing_send_api_does_not_claim_ready(self):
        run_lua("local a=Farm(); Flush(); a.env.C_ChatInfo.SendAddonMessage=nil; a:command('sync'); assert(a:text('SYNC BLOCKED')); assert(#BUS==0)")

    def test_new_member_adopts_existing_session_without_resetting_gold(self):
        run_lua("local a,b,n=Farm(); SkinLoot(a,2318,2); Flush(); local epoch=a.env.SkinningRotationDB.auto.epoch; local j=NewClient('New','Skinner',true); Group(a,b,n,j); j:load(); Flush(); assert(j.env.SkinningRotationDB.auto.epoch==epoch); assert(a.env.SkinningRotationDB.auto.skins==1); assert(Value(a)==3500)")

    def test_skip_consumes_only_current_players_turn(self):
        run_lua("local a,b,n=Farm(); b:command('skip'); assert(b.env.SkinningRotationDB.auto.turns==0); a:command('skip'); Flush(); assert(a.env.SkinningRotationDB.auto.turns==1); assert(a.env.SkinningRotationDB.auto.skins==0); assert(b:text('YOUR TURN'))")

    def test_auctionator_is_selectable_and_revalues_existing_items(self):
        run_lua("local a,b=Farm(); local link=SkinLoot(a,2318,4); assert(a.lastPriceSource=='dbmarket'); assert(a.lastPriceItem=='i:2318'); assert(Value(a)==7000); a:command('price auctionator'); Flush(); assert(Value(a)==3600); assert(a.lastAuctionLink==link); assert(b:text('[Auctionator]')); a:command('price tsm'); assert(Value(a)==7000)")

    def test_missing_tsm_data_stays_unpriced_without_silent_fallback(self):
        run_lua("local a,b=Farm(); a.tsmPrice=nil; SkinLoot(a,2318,3); Flush(); assert(Value(a)==0); assert(Missing(a)==3); assert(b:text('3 unpriced')); assert(a.lastAuctionLink==nil); a.tsmPrice=100; Tick(); assert(Value(a)==300); assert(Missing(a)==0)")

    def test_missing_addons_do_not_raise_or_use_vendor_value(self):
        run_lua("local a=Farm(); a.env.TSM_API=nil; a.env.Auctionator=nil; SkinLoot(a,2318,2); assert(Missing(a)==2); a:command('price auctionator'); assert(Missing(a)==2); assert(Value(a)==0)")

    def test_tsm_custom_source_is_saved_and_used(self):
        run_lua("local a=Farm(); a:command('tsm dbminbuyout'); SkinLoot(a,2318,1); assert(a.lastPriceSource=='dbminbuyout'); assert(a.env.SkinningRotationDB.valuation.tsmSource=='dbminbuyout')")

    def test_normal_loot_is_ignored_without_skinning(self):
        run_lua("local a=Farm(); local link='|Hitem:2318|h[Leather]|h'; a.loot={{link=link,quantity=3}}; a:fire('LOOT_READY'); a:fire('CHAT_MSG_LOOT',string.format(a.env.LOOT_ITEM_SELF_MULTIPLE,link,3)); assert(Value(a)==0)")

    def test_unlooted_items_do_not_count(self):
        run_lua("local a=Farm(); a.loot={{link='|Hitem:2318|h[Leather]|h',quantity=3}}; a:fire('UNIT_SPELLCAST_SUCCEEDED','player','bag-full',8613); a:fire('LOOT_READY'); a:fire('LOOT_CLOSED'); assert(Value(a)==0)")

    def test_other_players_loot_does_not_count(self):
        run_lua("local a=Farm(); local link='|Hitem:2318|h[Leather]|h'; a.loot={{link=link,quantity=3}}; a:fire('UNIT_SPELLCAST_SUCCEEDED','player','other-player',8613); a:fire('LOOT_READY'); a:fire('CHAT_MSG_LOOT','Bob receives loot: '..link..'x3.'); assert(Value(a)==0)")

    def test_cancelled_skinning_does_not_value_subsequent_loot(self):
        run_lua("local a=Farm(); local link='|Hitem:2318|h[Leather]|h'; a:fire('UNIT_SPELLCAST_START','player','failed',8613); a:fire('UNIT_SPELLCAST_FAILED','player','failed',8613); a.loot={{link=link,quantity=3}}; a:fire('LOOT_READY'); a:fire('CHAT_MSG_LOOT',string.format(a.env.LOOT_ITEM_SELF_MULTIPLE,link,3)); assert(Value(a)==0)")

    def test_duplicate_ready_and_chat_are_bounded_by_slot_quantity(self):
        run_lua("local a=Farm(); local link=SkinLoot(a,2318,3); a:fire('LOOT_READY'); a:fire('CHAT_MSG_LOOT',string.format(a.env.LOOT_ITEM_SELF_MULTIPLE,link,3)); assert(Value(a)==5250)")

    def test_loot_before_success_commits_only_after_success(self):
        run_lua("local a=Farm(); local link='|Hitem:2318|h[Leather]|h'; a.loot={{link=link,quantity=2}}; a:fire('UNIT_SPELLCAST_START','player','early-loot',8613); a:fire('LOOT_READY'); a:fire('CHAT_MSG_LOOT',string.format(a.env.LOOT_ITEM_SELF_MULTIPLE,link,2)); assert(Value(a)==0); a:fire('UNIT_SPELLCAST_SUCCEEDED','player','early-loot',8613); assert(Value(a)==3500)")

    def test_localized_self_loot_format(self):
        run_lua("local a=Farm(); a.env.LOOT_ITEM_SELF_MULTIPLE='Ihr erhaltet Beute: %1$s (%2$d).'; local link=SkinLoot(a,2318,1); a.loot={{link=link,quantity=4}}; a:fire('UNIT_SPELLCAST_START','player','localized',8613); a:fire('UNIT_SPELLCAST_SUCCEEDED','player','localized',8613); a:fire('LOOT_READY'); a:fire('CHAT_MSG_LOOT','Ihr erhaltet Beute: '..link..' (4).'); assert(Value(a)==8750)")

    def test_secret_price_and_loot_are_not_valued(self):
        run_lua("local a=Farm(); a.env.issecretvalue=function(v) return v==1750 or v=='protected' end; SkinLoot(a,2318,2); assert(Value(a)==0); assert(Missing(a)==2); a:fire('CHAT_MSG_LOOT','protected'); assert(Value(a)==0)")

    def test_old_wallet_totals_are_not_migrated_to_skin_value(self):
        run_lua("local a=NewClient('Ada','Skinner',true); a:load({gold={earned=999999,spent=0}}); assert(Value(a)==0); assert(next(a.env.SkinningRotationDB.valuation.items)==nil)")

    def test_localized_partial_stack_quantities(self):
        run_lua("local a=Farm(); a.env.LOOT_ITEM_SELF_MULTIPLE='Beute: %1$s (%2$d).'; local link='|Hitem:2318|h[Leather]|h'; a.loot={{link=link,quantity=5}}; a:fire('UNIT_SPELLCAST_START','player','partial',8613); a:fire('UNIT_SPELLCAST_SUCCEEDED','player','partial',8613); a:fire('LOOT_READY'); a:fire('CHAT_MSG_LOOT','Beute: '..link..' (3).'); assert(Value(a)==5250)")


