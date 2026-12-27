#ifndef VOX_NATIVE_CSS_FILTER_OPERATION_H
#define VOX_NATIVE_CSS_FILTER_OPERATION_H

typedef struct {
	int kind;
	float first;
	float second;
	float third;
	float red;
	float green;
	float blue;
	float alpha;
} NativeCSSFilterOperation;

#endif
