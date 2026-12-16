// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn array_prototype_every(mut vm VM) !Value { return array_predicate_query(mut vm, .every) }
