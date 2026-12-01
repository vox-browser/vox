module css

// Computed dimensions use canonical units even when their specified value
// keeps the author's unit for CSSOM serialization.
pub fn (value AngleStyleValue) absolutized(context ComputationContext) AngleStyleValue {
	_ = context
	if value.angle().unit() == canonical_angle_unit() {
		return value
	}
	return AngleStyleValue.create(Angle.make_degrees(value.angle().to_degrees()))
}

pub fn (value FrequencyStyleValue) absolutized(context ComputationContext) FrequencyStyleValue {
	_ = context
	if value.frequency().unit() == canonical_frequency_unit() {
		return value
	}
	return FrequencyStyleValue.create(Frequency.make_hertz(value.frequency().to_hertz()))
}

pub fn (value ResolutionStyleValue) absolutized(context ComputationContext) ResolutionStyleValue {
	_ = context
	if value.resolution().unit() == canonical_resolution_unit() {
		return value
	}
	return ResolutionStyleValue.create(Resolution.make_dots_per_pixel(value.resolution().to_dots_per_pixel()))
}

pub fn (value TimeStyleValue) absolutized(context ComputationContext) TimeStyleValue {
	_ = context
	if value.time().unit() == canonical_time_unit() {
		return value
	}
	return TimeStyleValue.create(Time.make_seconds(value.time().to_seconds()))
}
