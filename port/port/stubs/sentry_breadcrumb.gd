class_name SentryBreadcrumb
extends RefCounted
var message := ""
var category := ""
var type := ""
var level := 1
var data := {}
static func create(p_message: String = "") -> SentryBreadcrumb:
	var b := SentryBreadcrumb.new()
	b.message = p_message
	return b
