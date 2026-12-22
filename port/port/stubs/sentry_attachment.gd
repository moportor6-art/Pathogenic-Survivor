class_name SentryAttachment
extends RefCounted
var path := ""
var content_type := ""
static func create_with_path(p_path: String) -> SentryAttachment:
	var a := SentryAttachment.new()
	a.path = p_path
	return a
