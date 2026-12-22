class_name SentryOptions
extends RefCounted
const MASK_NONE := 0
const MASK_ERROR := 1
const MASK_WARNING := 2
const MASK_SCRIPT := 4
const MASK_SHADER := 8
var release := ""
var logger_event_mask := 0
var before_send := Callable()
var before_capture_screenshot := Callable()
