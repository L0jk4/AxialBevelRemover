## Description

"Deletes" wrong axial bevels to fix https://github.com/ValveSoftware/source-sdk-2013/issues/1903

### For peace of mind

Plugin modifies `CCollisionBSPData::map_brushsides`, but it is just where arrays of brushes' sides are put together one after each other. 
So we are basicly changing an individual brush's sides array located in a chunk named `map_brushsides`. 
Moreover in engine only collision accesses it, so there can be no side effects.
