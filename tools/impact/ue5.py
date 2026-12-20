"""Run from UE5 Editor > Execute Python Script. Requires Python Editor Script,
Editor Scripting Utilities and glTF Exporter. Creates a fresh Content folder.
Select a QS_Post StaticMesh to re-export edits or clear selection to import.
"""
from pathlib import Path
from uuid import uuid4
import unreal as ue

root = Path(__file__).resolve().parents[2]
src = root / 'godot/lab/QS_Post.glb'
out = root / 'tools/impact/UE_Post.glb'
selected = ue.EditorUtilityLibrary.get_selected_assets()
if not selected:
    task = ue.AssetImportTask()
    for key, value in dict(filename=str(src), automated=True, save=True,
                           replace_existing=False,
                           destination_path='/Game/Qirol/Impact_'+uuid4().hex[:8]).items():
        task.set_editor_property(key,value)
    ue.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    selected = task.get_objects()
meshes = [m for m in selected if isinstance(m,ue.StaticMesh)]
if len(meshes)!=1 or 'QS_Post' not in meshes[0].get_name():
    raise ValueError('Expected a single QS_Post static mesh')
if out.exists():
    raise FileExistsError('Move the previous UE_Post.glb first')
messages = ue.GLTFExporter.export_to_gltf(meshes[0],str(out),ue.GLTFExportOptions(),set())
if messages is None or not out.is_file() or out.stat().st_size<100:
    raise RuntimeError('Check Unreal output log for export errors')
ue.log('Validate with godot --headless --path godot -s res://tools/check_post.gd -- '+str(out))
