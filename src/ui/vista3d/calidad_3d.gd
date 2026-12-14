class_name Calidad3D
extends RefCounted
## Niveles de calidad de la vista 3D (0 baja, 1 media, 2 alta, 3 ultra) y el limite de fotogramas.
## Criterio: aprovechar la tarjeta es ganar imagen con fotogramas estables, no llevarla al 100 % (en un portatil eso es
## calor, ruido y bateria). Cada nivel cambia cosas que de verdad cuestan: antialias, resolucion 3D, tamano y suavidad
## de las sombras, oclusion ambiental, reflejos, niebla volumetrica, profundidad de campo y cuantos trozos y particulas
## salen en una captura.

const FRAGMENTOS: Array[int] = [6, 12, 20, 28]
const PARTICULAS: Array[float] = [0.0, 0.5, 1.0, 1.5]
## En baja 2048 y no 1024: con menos, la sombra de la lampara dejaba rayas sobre el tablero.
const ATLAS_SOMBRAS: Array[int] = [2048, 2048, 4096, 8192]
## Siempre a los pixeles de la pantalla: a 0,75 y estirada, la imagen se veia a cuadritos (el nivel bajo ya ahorra en
## todo lo demas).
const ESCALA_3D: Array[float] = [1.0, 1.0, 1.0, 1.0]
## Fotogramas por segundo que se pueden elegir; 0 = los de la pantalla (sincronia vertical).
const LIMITES_FPS: Array[int] = [0, 30, 60, 120]
## Con la ventana en segundo plano no hace falta mas que esto.
const FPS_SEGUNDO_PLANO: int = 30


static func nivel() -> int:
	return clampi(int(Ajustes.leer("calidad_3d")), 0, 3)


static func aplicar(cual: int, vista: SubViewport, entorno: Environment, atributos: CameraAttributesPractical,
		lampara: SpotLight3D) -> void:
	cual = clampi(cual, 0, 3)
	match cual:
		0:
			vista.msaa_3d = Viewport.MSAA_DISABLED
		1:
			vista.msaa_3d = Viewport.MSAA_2X
		2:
			vista.msaa_3d = Viewport.MSAA_4X
		_:
			vista.msaa_3d = Viewport.MSAA_8X
	## Ademas del MSAA (bordes de las piezas), un antialias de imagen: suaviza lo que el MSAA no ve (brillos finos,
	## cortes pintados por un sombreador, el borde de las sombras). En baja, el barato (FXAA); desde media, SMAA, que
	## no emborrona.
	vista.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if cual == 0 else Viewport.SCREEN_SPACE_AA_SMAA
	vista.anisotropic_filtering_level = Viewport.ANISOTROPY_4X if cual == 0 else Viewport.ANISOTROPY_16X
	vista.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vista.scaling_3d_scale = ESCALA_3D[cual]
	vista.positional_shadow_atlas_size = ATLAS_SOMBRAS[cual]
	vista.use_debanding = cual >= 2
	## En baja, el mismo filtro que en media: con el mas barato la sombra de la lampara dejaba rayas sobre el tablero.
	var filtro: RenderingServer.ShadowQuality = RenderingServer.SHADOW_QUALITY_SOFT_LOW
	if cual == 1:
		filtro = RenderingServer.SHADOW_QUALITY_SOFT_LOW
	elif cual == 2:
		filtro = RenderingServer.SHADOW_QUALITY_SOFT_HIGH
	elif cual == 3:
		filtro = RenderingServer.SHADOW_QUALITY_SOFT_ULTRA
	RenderingServer.positional_soft_shadow_filter_set_quality(filtro)
	lampara.shadow_enabled = true
	lampara.light_size = [0.0, 0.0, 0.12, 0.2][cual]
	lampara.shadow_blur = [0.6, 1.0, 1.3, 1.5][cual]
	entorno.glow_enabled = cual >= 1
	entorno.ssao_enabled = cual >= 1
	var oclusion: RenderingServer.EnvironmentSSAOQuality = RenderingServer.ENV_SSAO_QUALITY_LOW
	if cual == 2:
		oclusion = RenderingServer.ENV_SSAO_QUALITY_MEDIUM
	elif cual == 3:
		oclusion = RenderingServer.ENV_SSAO_QUALITY_HIGH
	RenderingServer.environment_set_ssao_quality(oclusion, cual < 3, 0.5, 2, 50.0, 300.0)
	entorno.ssil_enabled = cual >= 3
	entorno.ssr_enabled = cual >= 2
	entorno.ssr_max_steps = 32 if cual == 2 else 64
	entorno.volumetric_fog_enabled = cual >= 2
	RenderingServer.environment_set_volumetric_fog_volume_size(64 if cual == 2 else 96, 48 if cual == 2 else 64)
	RenderingServer.environment_set_volumetric_fog_filter_active(cual >= 3)
	atributos.dof_blur_far_enabled = cual >= 2


## Un numero que crece con lo que cuesta dibujar cada nivel (para las pruebas: subir de nivel nunca abarata).
static func costo(vista: SubViewport, entorno: Environment) -> int:
	var total: int = int(vista.msaa_3d) * 2 + vista.positional_shadow_atlas_size / 1024 + int(vista.scaling_3d_scale >= 1.0) * 2 \
		+ int(vista.screen_space_aa)
	for activo: bool in [entorno.glow_enabled, entorno.ssao_enabled, entorno.ssil_enabled, entorno.ssr_enabled,
			entorno.volumetric_fog_enabled]:
		total += int(activo) * 3
	return total


## Limite de fotogramas de todo el programa. En segundo plano baja a 30: no hay nada que mirar.
static func aplicar_limite_fps(en_segundo_plano: bool) -> void:
	var limite: int = maxi(0, int(Ajustes.leer("limite_fps")))
	if en_segundo_plano:
		limite = FPS_SEGUNDO_PLANO if limite == 0 else mini(limite, FPS_SEGUNDO_PLANO)
	Engine.max_fps = limite
