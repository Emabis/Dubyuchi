extends RefCounted
## Toy-only tuning. These settings do not change existing furniture rewards or decay.
const PLAY_FUN_INTERVAL := 1.0
const PLAY_FUN_GAIN := 1.0
const PICKUP_DISTANCE := 100.0
const DROP_DISTANCE := 180.0
const WORLD_SCALE := 2.0
const TOYS := [
    {
        "id": "teddy",
        "inventory_item_id": "teddy_bear",
        "name": "Teddy Bear",
        "texture": "res://assets/toys/pickup/teddy.png",
        "footprint": Vector2(24, 10),
        "start": Vector2(290, 630)
    },
    {
        "id": "car",
        "inventory_item_id": "toy_car",
        "name": "Toy Car",
        "texture": "res://assets/toys/pickup/car.png",
        "footprint": Vector2(30, 10),
        "start": Vector2(355, 680)
    },
    {
        "id": "dinosaur",
        "inventory_item_id": "toy_dinosaur",
        "name": "Toy Dinosaur",
        "texture": "res://assets/toys/pickup/dinosaur.png",
        "footprint": Vector2(24, 10),
        "start": Vector2(925, 600)
    },
    {
        "id": "ball",
        "inventory_item_id": "toy_ball",
        "name": "Ball",
        "texture": "res://assets/toys/pickup/ball.png",
        "footprint": Vector2(16, 16),
        "start": Vector2(805, 595)
    },
    {
        "id": "airplane",
        "inventory_item_id": "toy_airplane",
        "name": "Toy Airplane",
        "texture": "res://assets/toys/pickup/airplane.png",
        "footprint": Vector2(34, 10),
        "start": Vector2(865, 685)
    }
]
