module processmetrics

$if !darwin && !linux && !windows {
	pub fn memory_snapshot() MemorySnapshot {
		return MemorySnapshot{}
	}
}
