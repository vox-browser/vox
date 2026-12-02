module css

pub fn (value AngleStyleValue) absolutized(_ ComputationContext) StyleValue {
	if value.angle_.unit() == canonical_angle_unit() {
		return value
	}
	return AngleStyleValue.create(Angle.make_degrees(value.angle_.to_degrees()))
}

pub fn (value FrequencyStyleValue) absolutized(_ ComputationContext) StyleValue {
	if value.frequency_.unit() == canonical_frequency_unit() {
		return value
	}
	return FrequencyStyleValue.create(Frequency.make_hertz(value.frequency_.to_hertz()))
}

pub fn (value ResolutionStyleValue) absolutized(_ ComputationContext) StyleValue {
	if value.resolution_.unit() == canonical_resolution_unit() {
		return value
	}
	return ResolutionStyleValue.create(Resolution.make_dots_per_pixel(value.resolution_.to_dots_per_pixel()))
}

pub fn (value TimeStyleValue) absolutized(_ ComputationContext) StyleValue {
	if value.time_.unit() == canonical_time_unit() {
		return value
	}
	return TimeStyleValue.create(Time.make_seconds(value.time_.to_seconds()))
}
