--!strict
--[[
  Config · Planet Generator
  Etapa 0 - Configuracion (shared)

  Unico lugar para los nombres y limites que un place puede cambiar sin tocar el
  codigo del generador. Todos los modulos leen estos valores; nada mas esta fijo
  en el codigo.

  Este modulo vive en ReplicatedStorage.PlanetGenerator.Config y lo usan servidor,
  cliente y los modulos compartidos.
]]

local Config = {
	-- Carpeta de MaterialService con las copias de MaterialVariant de 5 y 20 studs.
	-- Cada copia usa el mismo nombre base que las cadenas de Materiales.SURFACES
	-- (por ejemplo "03_048_Grass001"). Si la carpeta no existe, los trozos usan
	-- SmoothPlastic sin errores.
	MaterialFolder = "PlanetMaterials",

	-- Atributos del jugador que usa el dueno de la camara y la prueba de caminar.
	-- Cambia solo los valores si tu juego usa otros nombres.
	Attributes = {
		FlightActive = "FlightActive",
		FreecamActive = "FreecamActive",
		PlanetWalkActive = "PlanetWalkActive",
		Swimming = "PlanetSwimming",
	},

	-- Etiqueta de CollectionService para piezas o modelos que deben seguir
	-- visibles en la vista orbital.
	Tags = {
		OrbitalForeground = "PlanetOrbitalForeground",
	},

	-- Entrada de la caminata planetaria (PlanetWalkSession).
	-- Si ReplicatedStorage.Inputs tiene un hijo con este nombre (un InputContext con
	-- las acciones Move, Jump, Dive y Look), WalkInput lo usa.
	-- Si no existe, WalkInput usa el teclado y el raton con las teclas de abajo.
	WalkInputContext = "PlanetWalk",

	-- Teclas de la entrada de respaldo de WalkInput.
	Keys = {
		Forward = Enum.KeyCode.W,
		Back = Enum.KeyCode.S,
		Left = Enum.KeyCode.A,
		Right = Enum.KeyCode.D,
		Jump = Enum.KeyCode.Space,
		Dive = Enum.KeyCode.LeftControl,
	},
}

-- Ganchos opcionales de la vista orbital.
-- Devuelve los modelos que deben dibujarse encima del planeta cuando el jugador
-- vuela cerca de el. Por defecto no se dibuja ninguno.
function Config.getOrbitalForeground(): { Instance }
	return {}
end

-- Dado el asiento en el que se sienta el jugador, devuelve el modelo del vehiculo
-- que debe verse sobre la vista orbital, o nil si no hay ninguno.
function Config.getOrbitalShip(seat: BasePart): Model?
	return nil
end

return Config
