# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

RescueMap is an iOS app built with SwiftUI that displays KML/KMZ map files with annotations and overlays. The app focuses on parsing and rendering geospatial data from Google Earth files.

## Development Commands

### Build & Run
- Build: `Cmd+B` in Xcode or use `xcodebuild` command line
- Run: `Cmd+R` in Xcode to run on simulator/device
- Test: `Cmd+U` in Xcode or `xcodebuild test` command line

### Testing
The project uses Swift Testing framework (not XCTest). Test files are located in `RescueMapTests/`.

## Architecture Overview

### Core Components

1. **KMLParser** (`KMLParser.swift`): XML parser that extracts annotations (points) and overlays (polygons) from KML data. Handles style mapping for custom icons and maintains state during XML parsing.

2. **KMZLoader** (`KMZLoader.swift`): Handles KMZ file extraction using ZIPFoundation. Extracts to temporary directory and provides local file URL resolution for embedded resources.

3. **KMLMapView** (`KMLMapView.swift`): UIViewRepresentable wrapper around MKMapView. Implements MKMapViewDelegate for custom annotation views and overlay rendering.

4. **MapView** (`MapView.swift`): SwiftUI view that coordinates KMZ loading and map display. Contains the main data flow logic.

### Data Flow
1. `MapView.loadKMZMap()` loads KMZ file from app bundle
2. `KMZLoader` extracts and locates KML file
3. `KMLParser` parses KML data into annotations and overlays
4. Icon resolution happens through `KMZLoader.localFileURL()`
5. `KMLMapView` renders everything on the map

### Dependencies
- **ZIPFoundation**: Required for KMZ file extraction
- **MapKit**: Core mapping functionality
- **SwiftUI**: UI framework

### Key Files
- `RescueMapApp.swift`: App entry point
- `ContentView.swift`: Tab-based main interface (Chinese locale)
- `Item.swift`: Data model (currently unused)

## Important Notes

- The app includes Chinese text ("地圖" for map tab)
- KMZ files are loaded from the app bundle (`googlemap.kmz`)
- Icons can be local files within KMZ or remote URLs
- Polygons are rendered with red stroke and semi-transparent fill
- Temporary files are created during KMZ extraction