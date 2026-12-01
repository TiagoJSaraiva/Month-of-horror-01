class_name HookRules
extends RefCounted
## Regras puras da física do anzol: arrasto do ar, empuxo e arrasto da água, assentamento e limite
## da linha. O anzol é tratado como uma esfera (a boia) de raio [param radius] e massa
## [param mass]. Quem aplica o resultado ao corpo é o FishingHook.

## Densidade da água do mar e do ar, em kg/m³.
const WATER_DENSITY: float = 1025.0
const AIR_DENSITY: float = 1.2
## Coeficiente de arrasto de uma esfera.
const SPHERE_DRAG_COEFFICIENT: float = 0.47


## Quanto da esfera está abaixo da superfície: a altura da calota submersa, de 0 (fora d'água) a
## 2 × raio (afundada por inteiro). [param surface_y] é a altura da água e [param center_y] a do
## centro da esfera.
static func immersion(surface_y: float, center_y: float, radius: float) -> float:
	return clampf(surface_y - (center_y - radius), 0.0, 2.0 * radius)


## Volume da calota submersa, em m³: π·h²·(3r − h)/3. Com h = 2r dá o volume da esfera inteira.
static func submerged_volume(immersion_height: float, radius: float) -> float:
	var h: float = clampf(immersion_height, 0.0, 2.0 * radius)
	return PI * h * h * (3.0 * radius - h) / 3.0


## Área, em m², que a parte submersa mostra a quem a olha de lado (arrasto horizontal): o segmento
## circular da esfera cortado pela superfície.
static func lateral_area(immersion_height: float, radius: float) -> float:
	var h: float = clampf(immersion_height, 0.0, 2.0 * radius)
	if h <= 0.0:
		return 0.0
	var chord: float = sqrt(maxf(2.0 * radius * h - h * h, 0.0))
	return radius * radius * acos((radius - h) / radius) - (radius - h) * chord


## Área, em m², que a parte submersa mostra a quem a olha de cima ou de baixo (arrasto vertical):
## o círculo da linha d'água, que passa a valer a seção inteira da esfera depois do equador.
static func vertical_area(immersion_height: float, radius: float) -> float:
	var h: float = clampf(immersion_height, 0.0, 2.0 * radius)
	if h >= radius:
		return PI * radius * radius
	return PI * (2.0 * radius * h - h * h)


## Aceleração para cima do empuxo (princípio de Arquimedes): peso do volume de água deslocado,
## dividido pela massa.
static func buoyancy_acceleration(
	immersion_height: float, radius: float, mass: float, gravity: float
) -> float:
	return WATER_DENSITY * submerged_volume(immersion_height, radius) * gravity / mass


## Coeficiente do arrasto quadrático, em 1/m: ½·ρ·Cd·A / m. A aceleração de arrasto é este valor
## vezes |v|·v, contra a velocidade.
static func drag_coefficient(density: float, area: float, mass: float) -> float:
	return 0.5 * density * SPHERE_DRAG_COEFFICIENT * area / mass


## Aceleração do arrasto quadrático sobre [param velocity], integrada de forma implícita:
## a velocidade do passo é v / (1 + c·|v|·dt), então o arrasto nunca inverte o movimento, por mais
## forte que seja (na água o coeficiente chega a dezenas de 1/m). [param horizontal_coefficient]
## age em x e z; [param vertical_coefficient], em y.
static func drag_acceleration(
	velocity: Vector3, horizontal_coefficient: float, vertical_coefficient: float, delta: float
) -> Vector3:
	var speed: float = velocity.length()
	var horizontal_factor: float = 1.0 / (1.0 + horizontal_coefficient * speed * delta)
	var vertical_factor: float = 1.0 / (1.0 + vertical_coefficient * speed * delta)
	var slowed: Vector3 = Vector3(
		velocity.x * horizontal_factor, velocity.y * vertical_factor, velocity.z * horizontal_factor
	)
	return (slowed - velocity) / delta


## Aceleração do arrasto do ar sobre a esfera inteira.
static func air_acceleration(
	velocity: Vector3, radius: float, mass: float, delta: float
) -> Vector3:
	var coefficient: float = drag_coefficient(AIR_DENSITY, PI * radius * radius, mass)
	return drag_acceleration(velocity, coefficient, coefficient, delta)


## Aceleração extra de um anzol com [param immersion_height] da esfera na água, somada à gravidade
## do motor: empuxo para cima, arrasto da água e o puxão de [param pull_force] (N) para baixo, que
## é a mordida do peixe. Fora d'água (altura 0), é zero.
static func water_acceleration(
	immersion_height: float,
	velocity: Vector3,
	radius: float,
	mass: float,
	gravity: float,
	pull_force: float,
	delta: float,
) -> Vector3:
	if immersion_height <= 0.0:
		return Vector3.ZERO
	var horizontal: float = drag_coefficient(
		WATER_DENSITY, lateral_area(immersion_height, radius), mass
	)
	var vertical: float = drag_coefficient(
		WATER_DENSITY, vertical_area(immersion_height, radius), mass
	)
	var lift: Vector3 = Vector3(
		0.0, buoyancy_acceleration(immersion_height, radius, mass, gravity) - pull_force / mass, 0.0
	)
	return lift + drag_acceleration(velocity, horizontal, vertical, delta)


## Diz se o anzol está parado o bastante para ser dado como assentado: velocidade abaixo de
## [param max_speed].
static func is_resting(speed: float, max_speed: float) -> bool:
	return speed <= max_speed


## Velocidade do anzol com a linha no limite: tira a parte que o afasta da vara. Dentro do limite,
## não muda nada.
static func limit_velocity(
	position: Vector3, velocity: Vector3, anchor: Vector3, max_length: float
) -> Vector3:
	var offset: Vector3 = position - anchor
	var distance: float = offset.length()
	if distance < max_length or distance <= 0.0001:
		return velocity
	var outward: Vector3 = offset / distance
	var radial: float = velocity.dot(outward)
	if radial <= 0.0:
		return velocity
	return velocity - outward * radial


## Aceleração que a linha esticada além de [param max_length] puxa o anzol em direção à vara,
## como uma mola. Com folga, é zero.
static func pull_acceleration(
	position: Vector3, anchor: Vector3, max_length: float, stiffness: float
) -> Vector3:
	var offset: Vector3 = anchor - position
	var distance: float = offset.length()
	var excess: float = distance - max_length
	if excess <= 0.0 or distance <= 0.0001:
		return Vector3.ZERO
	return offset / distance * stiffness * excess
