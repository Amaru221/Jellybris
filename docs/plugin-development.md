# Plugin Jellybris — desarrollo y estructura (E4-T2)

- **Fecha:** 2026-12-16
- **Tarea:** E4-T2 — Crear el proyecto de plugin para Jellyfin 12.x
- **Decisiones:** D-04 (alcance MVP), D-05 (Jellyfin 12.x mínimo, referencia 12.4.0)

## Requisitos

- **SDK de .NET 10** (`net10.0`), que es el `TargetFramework` usado por
  Jellyfin 12.x y por los paquetes `Jellyfin.Controller` / `Jellyfin.Model`
  12.4.0.
- En la máquina de desarrollo actual el SDK 10.0.405 está instalado sin añadir
  al `PATH` global en `C:\Users\null221\.dotnet10`:
  ```powershell
  $env:Path = 'C:\Users\null221\.dotnet10;' + $env:Path
  ```
- No hace falta el servidor Jellyfin completo para compilar ni para los tests
  unitarios; los ensamblados del servidor llegan por NuGet.

## Estructura

```text
plugin/
├── global.json                                  # SDK .NET 10 (10.0.100+, roll-forward de feature)
├── Jellyfin.Plugin.Jellybris.sln
├── Jellyfin.Plugin.Jellybris/
│   ├── Jellyfin.Plugin.Jellybris.csproj
│   ├── Plugin.cs                                # BasePlugin<PluginConfiguration>
│   ├── PluginServiceRegistrator.cs              # IPluginServiceRegistrator (DI)
│   ├── Configuration/PluginConfiguration.cs
│   ├── Services/PluginInfoService.cs
│   ├── plugin.xml                               # manifiesto con rango de compatibilidad
│   └── meta.json                                # metadatos de instalación Jellyfin
└── Jellyfin.Plugin.Jellybris.Tests/
    ├── Jellyfin.Plugin.Jellybris.Tests.csproj
    ├── PluginTests.cs
    ├── PluginServiceRegistratorTests.cs
    └── PluginManifestTests.cs
```

## Decisiones técnicas de E4-T2

- **TargetFramework:** `net10.0` (fijado según el SDK de plugins de Jellyfin
  12.x; los paquetes `Jellyfin.Controller` y `Jellyfin.Model` 12.4.0 declaran
  `net10.0`).
- **Referencias del plugin:** `Jellyfin.Controller` 12.4.0 y `Jellyfin.Model`
  12.4.0 con `ExcludeAssets="runtime"` para que la DLL del plugin no arrastre
  los ensamblados del servidor. El proyecto de tests sí los referencia en
  tiempo de ejecución para poder instanciar `Plugin` con mocks.
- **Identidad:** nombre `Jellybris`, GUID estable
  `e3c8cfac-dbf7-450c-a4e4-224c8911a638`, versión `0.1.0.0`.
- **Compatibilidad:** `TargetAbi` y `MinServerVersion` `12.0.0.0` (mínimo
  Jellyfin 12.x), `MaxServerVersion` `12.99.99.99` (toda la rama 12.x) y
  `TestedServerVersion` `12.4.0.0` (referencia D-05).
- **Registro:** `Plugin` hereda de `BasePlugin<PluginConfiguration>` y expone
  `Instance`; `PluginServiceRegistrator` implementa
  `IPluginServiceRegistrator` y registra `PluginInfoService` como singleton en
  el contenedor de dependencias de Jellyfin.
- **Manifiestos:** `plugin.xml` es el manifiesto de proyecto solicitado en
  E4-T2 y `meta.json` se incluye para que Jellyfin identifique el plugin al
  instalarlo. Los tests comprueban que ambos coinciden con la identidad y
  versión del ensamblado.

## Comandos

Desde la carpeta `plugin/`:

```powershell
$env:Path = 'C:\Users\null221\.dotnet10;' + $env:Path
dotnet restore Jellyfin.Plugin.Jellybris.sln
dotnet test Jellyfin.Plugin.Jellybris.sln --nologo
dotnet build Jellyfin.Plugin.Jellybris.sln -c Release --nologo
```

La salida Release del plugin queda en
`plugin/Jellyfin.Plugin.Jellybris/bin/Release/net10.0/` con
`Jellyfin.Plugin.Jellybris.dll`, `plugin.xml` y `meta.json` (sin los
ensamblados del servidor). El empaquetado ZIP/DLL instalable y la publicación
del manifiesto de repositorio corresponden a **E4-T11**.

## Siguientes pasos

- **E4-T3:** controlador REST autenticado con autorización por usuario y
  acceso al `itemId`.
- **E4-T4:** almacenamiento persistente (SQLite recomendado en la carpeta de
  datos del plugin) con índices y migraciones.
