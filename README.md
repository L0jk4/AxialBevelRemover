## Description

"Deletes" wrong axial bevels to fix https://github.com/ValveSoftware/source-sdk-2013/issues/1903

### For peace of mind

The plugin modifies `CCollisionBSPData::map_brushsides`, but this is simply where the arrays of brush sides are stored consecutively, one after another. So, essentially, we are modifying an individual brush’s side array located in a chunk named `map_brushsides`. Moreover, in the engine, this data is accessed only by the collision system, so there can be no side effects.
