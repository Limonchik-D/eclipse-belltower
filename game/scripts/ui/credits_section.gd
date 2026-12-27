class_name CreditsSection
extends Resource
## Один раздел титров: заголовок и строки под ним.

@export var heading: String = ""
@export_multiline var body: String = ""
## Крупно — имена, мельче — лицензии.
@export var body_size: int = 34
