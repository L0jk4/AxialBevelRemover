#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>

public Plugin myinfo =
{
	name        = "AxialBevelRemover",
	author      = "Lojka",
	description = "Removes wrong axial bevels which break brush's collision",
	version     = "1.0",
	url         = "https://github.com/L0jk4/AxialBevelRemover"
};

CCollisionBSPData g_BSPData;

#define GAMEDATA_FILE	"AxialBevelRemover.games"
public void OnPluginStart()
{
    GameData hGameData = new GameData(GAMEDATA_FILE);
	if (hGameData == null)
	{
	    delete hGameData;
		SetFailState("could not read gamedata file \"%s.txt\"", GAMEDATA_FILE);
	}

    g_BSPData.addr = hGameData.GetAddress("g_BSPData");
	if (g_BSPData.addr == Address_Null)
	{
        delete hGameData;
		SetFailState("failed to resolve \"g_BSPData\" address");
	}

	InitOffsets(hGameData);
    delete hGameData;
    
	RemoveWrongAxialBevels(); // to cover lateload
}

public void OnMapStart()
{
	RemoveWrongAxialBevels();
}

// "remove" axial bevels past the first six sides from brushes
// by overriding each corrupted brush's sides array: shifting elements and decreasing numsides (the effective array length)
void RemoveWrongAxialBevels()
{
	int readIndex, writeIndex, firstSideIndex, numSides;
	bool removedAnySides;
	M_cbrush_t brush;
	cbrushside_t side;

	int numBrushesPatched = 0;
	int numSidesRemoved = 0;

	g_BSPData.Refresh(); // read array bases, numbrushes

	for (int i = 0; i < g_BSPData.numbrushes; i++)
	{
		brush = g_BSPData.GetBrush(i);

		numSides = brush.numsides;
		if (numSides == 0xFFFF) continue; // #define NUMSIDES_BOXBRUSH	0xFFFF
		if (numSides <= 6) continue;

		firstSideIndex = brush.firstbrushside;
		writeIndex = firstSideIndex + 6;
		removedAnySides = false;

		for (readIndex = firstSideIndex + 6; readIndex < firstSideIndex + numSides; readIndex++)
		{
			side.LoadFrom(g_BSPData.GetBrushSide(readIndex));

			if (side.bBevel && side.plane.IsAxial())
			{
				removedAnySides = true; 
				numSidesRemoved++;
			}
			else 
			{
				if (removedAnySides) // shift the side if we "removed" (skipped) any
					side.StoreTo(g_BSPData.GetBrushSide(writeIndex));
				writeIndex++;
			}
		}

		if (removedAnySides) 
		{   // e.g. firstSideIndex = #1, writeIndex = #5 <=> last written is #4, numsides: 4 = 5-1
			brush.numsides = writeIndex - firstSideIndex; 
			numBrushesPatched++;
		}
	}

	LogMessage("scanned %d brushes | modified %d of them | wrong axial bevels removed: %d", g_BSPData.numbrushes, numBrushesPatched, numSidesRemoved);
}

// ================================  helpers  =================================================================

enum struct Offsets
{
	int cplane_t__normal;

	int cbrushside_t__plane;
	int cbrushside_t__surfaceIndex;
	int cbrushside_t__bBevel;
	int cbrushside_t___size;

	int cbrush_t__contents;
	int cbrush_t__numsides;
	int cbrush_t__firstbrushside;
	int cbrush_t___size;

	int CCollisionBSPData__numbrushes;
	int CCollisionBSPData__map_brushes;
	int CCollisionBSPData__map_brushsides;

	int Fetch(GameData hGameData, const char[] key)
	{
		int value = hGameData.GetOffset(key);
		if (value == -1)
		{
			SetFailState("missing offset \"%s\" in gamedata", key);
		}
		return value;
	}
}
Offsets g_Offsets;

void InitOffsets(GameData hGameData)
{
	g_Offsets.cplane_t__normal              = g_Offsets.Fetch(hGameData, "cplane_t::normal");

	g_Offsets.cbrushside_t__plane           = g_Offsets.Fetch(hGameData, "cbrushside_t::plane");
	g_Offsets.cbrushside_t__surfaceIndex    = g_Offsets.Fetch(hGameData, "cbrushside_t::surfaceIndex");
	g_Offsets.cbrushside_t__bBevel          = g_Offsets.Fetch(hGameData, "cbrushside_t::bBevel");
	g_Offsets.cbrushside_t___size           = g_Offsets.Fetch(hGameData, "cbrushside_t size");

	g_Offsets.cbrush_t__contents            = g_Offsets.Fetch(hGameData, "cbrush_t::contents");
	g_Offsets.cbrush_t__numsides            = g_Offsets.Fetch(hGameData, "cbrush_t::numsides");
	g_Offsets.cbrush_t__firstbrushside      = g_Offsets.Fetch(hGameData, "cbrush_t::firstbrushside");
	g_Offsets.cbrush_t___size               = g_Offsets.Fetch(hGameData, "cbrush_t size");

	g_Offsets.CCollisionBSPData__map_brushsides  = g_Offsets.Fetch(hGameData, "CCollisionBSPData::map_brushsides");
	g_Offsets.CCollisionBSPData__numbrushes      = g_Offsets.Fetch(hGameData, "CCollisionBSPData::numbrushes");
	g_Offsets.CCollisionBSPData__map_brushes     = g_Offsets.Fetch(hGameData, "CCollisionBSPData::map_brushes");
}

methodmap AddressBase
{
	property Address Address
	{
		public get() { return view_as<Address>(this); }
	}
}

Address operator+(Address l, int r)
{
	return l + view_as<Address>(r);
}

methodmap M_cplane_t < AddressBase
{
	public M_cplane_t(Address addr)
	{
		return view_as<M_cplane_t>(addr);
	}

	property float normal_x
	{
		public get() { return view_as<float>(LoadFromAddress(this.Address + g_Offsets.cplane_t__normal + 0, NumberType_Int32)); }
		public set(float value) { StoreToAddress(this.Address + g_Offsets.cplane_t__normal + 0, value, NumberType_Int32); }
	}

	property float normal_y
	{
		public get() { return view_as<float>(LoadFromAddress(this.Address + g_Offsets.cplane_t__normal + 4, NumberType_Int32)); }
		public set(float value) { StoreToAddress(this.Address + g_Offsets.cplane_t__normal + 4, value, NumberType_Int32); }
	}

	property float normal_z
	{
		public get() { return view_as<float>(LoadFromAddress(this.Address + g_Offsets.cplane_t__normal + 8, NumberType_Int32)); }
		public set(float value) { StoreToAddress(this.Address + g_Offsets.cplane_t__normal + 8, value, NumberType_Int32); }
	}

	public bool IsAxial()
	{
		float x = this.normal_x, y = this.normal_y, z = this.normal_z;
		return (x == 1.0 || x == -1.0 || 
                y == 1.0 || y == -1.0 || 
                z == 1.0 || z == -1.0);
	}
}

methodmap M_cbrushside_t < AddressBase
{
	public M_cbrushside_t(Address addr)
	{
		return view_as<M_cbrushside_t>(addr);
	}

	property M_cplane_t plane
	{
		public get() { return view_as<M_cplane_t>(LoadFromAddress(this.Address + g_Offsets.cbrushside_t__plane, NumberType_Int32)); }
		public set(M_cplane_t value) 			 { StoreToAddress(this.Address + g_Offsets.cbrushside_t__plane, value, NumberType_Int32); }
	}

	property int surfaceIndex
	{
		public get() {  return LoadFromAddress(this.Address + g_Offsets.cbrushside_t__surfaceIndex, NumberType_Int16); }
		public set(int value) { StoreToAddress(this.Address + g_Offsets.cbrushside_t__surfaceIndex, value, NumberType_Int16); }
	}

	property bool bBevel
	{
		public get() {   return LoadFromAddress(this.Address + g_Offsets.cbrushside_t__bBevel, NumberType_Int16); }
		public set(bool value) { StoreToAddress(this.Address + g_Offsets.cbrushside_t__bBevel, value, NumberType_Int16); }
	}
}

enum struct cbrushside_t
{
	M_cplane_t plane;
	int surfaceIndex;
	bool bBevel;

	void LoadFrom(M_cbrushside_t side)
	{
		this.plane 			= side.plane;
		this.surfaceIndex 	= side.surfaceIndex;
		this.bBevel 		= side.bBevel;
	}
	void StoreTo(M_cbrushside_t side)
	{
		side.plane 			= this.plane;
		side.surfaceIndex 	= this.surfaceIndex;
		side.bBevel 		= this.bBevel;
	}
}


methodmap M_cbrush_t < AddressBase
{
	public M_cbrush_t(Address addr)
	{
		return view_as<M_cbrush_t>(addr);
	}

	// property int contents
	// {
	// 	public get() {  return LoadFromAddress(this.Address + g_Offsets.cbrush_t__contents, NumberType_Int32); }
	// 	public set(int value) { StoreToAddress(this.Address + g_Offsets.cbrush_t__contents, value, NumberType_Int32); }
	// }

	property int numsides
	{
		public get() {  return LoadFromAddress(this.Address + g_Offsets.cbrush_t__numsides, NumberType_Int16); }
		public set(int value) { StoreToAddress(this.Address + g_Offsets.cbrush_t__numsides, value, NumberType_Int16); }
	}

	property int firstbrushside
	{
		public get() {  return LoadFromAddress(this.Address + g_Offsets.cbrush_t__firstbrushside, NumberType_Int16); }
		public set(int value) { StoreToAddress(this.Address + g_Offsets.cbrush_t__firstbrushside, value, NumberType_Int16); }
	}
}

enum struct CCollisionBSPData
{
	Address addr;

	Address map_brushsides;
	Address map_brushes;
	int numbrushes;

	void Refresh()
	{
		this.map_brushsides = view_as<Address> (LoadFromAddress(this.addr + g_Offsets.CCollisionBSPData__map_brushsides, NumberType_Int32));
		this.map_brushes    = view_as<Address> (LoadFromAddress(this.addr + g_Offsets.CCollisionBSPData__map_brushes,    NumberType_Int32));
		this.numbrushes		=					LoadFromAddress(this.addr + g_Offsets.CCollisionBSPData__numbrushes,	 NumberType_Int32);
	} 
	
	M_cbrushside_t GetBrushSide(int index)
	{
		return view_as<M_cbrushside_t>(this.map_brushsides + index * g_Offsets.cbrushside_t___size);
	}

	M_cbrush_t GetBrush(int index)
	{
		return view_as<M_cbrush_t>(this.map_brushes + index * g_Offsets.cbrush_t___size);
	}
}
