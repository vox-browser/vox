module passwordmanager

import crypto.rand as crypto_rand

pub const minimum_password_length = 8

pub struct GeneratorOptions {
pub:
	length int = 20
}

const lowercase_chars = 'abcdefghijkmnopqrstuvwxyz'
const uppercase_chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ'
const digit_chars = '23456789'
const symbol_chars = '!@#\$%^&*-_=+?'

fn next_random_byte(mut buffer []u8, mut cursor int) !u8 {
	if cursor >= buffer.len {
		buffer = crypto_rand.bytes(64)!
		cursor = 0
	}
	value := buffer[cursor]
	cursor++
	return value
}

// random_choice rejects bytes above the largest multiple of the alphabet size
// so every character is equally likely.
fn random_choice(mut buffer []u8, mut cursor int, alphabet string) !u8 {
	limit := 256 - (256 % alphabet.len)
	for {
		value := next_random_byte(mut buffer, mut cursor)!
		if int(value) < limit {
			return alphabet[int(value) % alphabet.len]
		}
	}
	return error('unreachable')
}

// generate_password draws from the operating system's cryptographic random
// source and guarantees at least one character from every class before
// filling the rest and shuffling.
pub fn generate_password(options GeneratorOptions) !string {
	if options.length < minimum_password_length {
		return error('Password length must be at least ${minimum_password_length} characters.')
	}
	alphabet := lowercase_chars + uppercase_chars + digit_chars + symbol_chars
	mut buffer := crypto_rand.bytes(64)!
	mut cursor := 0
	mut password := []u8{cap: options.length}
	for group in [lowercase_chars, uppercase_chars, digit_chars, symbol_chars] {
		password << random_choice(mut buffer, mut cursor, group)!
	}
	for password.len < options.length {
		password << random_choice(mut buffer, mut cursor, alphabet)!
	}
	for index := password.len - 1; index > 0; index-- {
		swap := int(next_random_byte(mut buffer, mut cursor)!) % (index + 1)
		temporary := password[index]
		password[index] = password[swap]
		password[swap] = temporary
	}
	return password.bytestr()
}
