"""The shared animation library: KayKit's base set under our names, and the moves made for our heroes (moves.py)."""
import bpy, importlib
import kit
BASE = {"idle": "Unarmed_Idle", "run": "Running_A", "run_l": "Running_Strafe_Left", "run_r": "Running_Strafe_Right", "back": "Walking_Backwards",
    "hit": "Hit_A", "hit2": "Hit_B", "die": "Death_A", "die2": "Death_B", "cheer": "Cheer", "block": "Blocking", "block_in": "Block", "bash": "Block_Attack",
    "chop": "1H_Melee_Attack_Chop", "slash": "1H_Melee_Attack_Slice_Diagonal", "slash2": "1H_Melee_Attack_Slice_Horizontal", "stab": "1H_Melee_Attack_Stab",
    "big_chop": "2H_Melee_Attack_Chop", "big_slash": "2H_Melee_Attack_Slice", "spin": "2H_Melee_Attack_Spin", "whirl": "2H_Melee_Attack_Spinning", "big_idle": "2H_Melee_Idle",
    "dash": "Dodge_Forward", "raise": "Spellcast_Raise", "cast": "Spellcast_Shoot", "channel": "Spellcasting", "jump": "Jump_Full_Short", "throw": "Throw", "sit": "Sit_Chair_Idle"}

def export(out):
    from build import drop_ik
    arm = kit.rig([])
    names = {v: k for k, v in BASE.items()}
    for a in list(bpy.data.actions):
        if a.name in names: a.name = names[a.name]
        else: bpy.data.actions.remove(a)
    try:
        m = importlib.import_module("moves"); m.add(arm)
        import sys
        if "--impacts" in sys.argv: m.impacts(arm)
    except ModuleNotFoundError:
        pass
    drop_ik(arm)
    for t in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(t)
    arm.animation_data.action = None
    for a in bpy.data.actions:
        t = arm.animation_data.nla_tracks.new(); t.name = a.name
        s = t.strips.new(a.name, 0, a)
        if a.slots: s.action_slot = a.slots[0]
    bpy.ops.export_scene.gltf(filepath=f"{out}/anims.glb", export_animations=True, export_animation_mode="NLA_TRACKS", export_yup=True, export_force_sampling=True, export_optimize_animation_size=True, export_def_bones=False)
    print("anims", len(bpy.data.actions))
