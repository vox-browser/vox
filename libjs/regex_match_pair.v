module libjs

pub struct RegexMatchPair {
pub:
	start uint
	end uint
}

pub fn regex_capture_pair(slots []i32,group uint) ?RegexMatchPair {
	if group >= uint(slots.len/2) { return none }
	index := int(group)*2
	if slots[index] < 0 || slots[index+1] < 0 { return none }
	return RegexMatchPair{start:uint(slots[index]),end:uint(slots[index+1])}
}

interface RegexMatchSink {
mut:
	push(found RegexMatchPair) bool
}

struct RegexFixedMatchBuffer {
	data &i32 = unsafe { nil }
	capacity int
mut:
	count int
}

fn (mut buffer RegexFixedMatchBuffer) push(found RegexMatchPair) bool {
	index := buffer.count*2
	if index+1 >= buffer.capacity { return false }
	unsafe { buffer.data[index] = i32(found.start); buffer.data[index+1] = i32(found.end) }
	buffer.count++
	return true
}

struct RegexGrowingMatchBuffer {
mut:
	matches []RegexMatchPair
}

fn (mut buffer RegexGrowingMatchBuffer) push(found RegexMatchPair) bool {
	buffer.matches << found
	return true
}
