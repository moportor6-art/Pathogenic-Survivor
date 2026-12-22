class_name SentrySDK
extends RefCounted
## Sustituto sin red del SDK de Sentry (el port no manda reportes a nadie).

const LEVEL_DEBUG := 0
const LEVEL_INFO := 1
const LEVEL_WARNING := 2
const LEVEL_ERROR := 3
const LEVEL_FATAL := 4

static func init(_configurar: Callable = Callable()) -> void: pass
static func close() -> void: pass
static func add_breadcrumb(_b) -> void: pass
static func add_attachment(_a) -> void: pass
static func set_tag(_k: String, _v: String) -> void: pass
static func capture_message(_m: String, _nivel: int = LEVEL_INFO) -> String: return ""
static func capture_feedback(_f) -> void: pass
