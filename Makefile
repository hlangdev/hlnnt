HLC ?= hlc
HLCHECK ?= hlcheck
HVC ?= hvc
OPT ?= -O3
BUILD_DIR ?= build
BIN := $(BUILD_DIR)/hlnnt
LIB_MODULES := src/math_ops.hln src/rng.hln src/tensor.hln src/config.hln \
  src/transformer.hln src/channel.hln src/nnt.hln src/looped.hln \
  src/optim.hln src/tasks.hln src/gpu_kernels.hln src/gpu_train.hln \
  src/sft_data.hln src/lora_train.hln src/showcase.hln

.PHONY: all build test check check-hv demo clean

all: build

build: $(BIN)

$(BIN): src/main.hln $(LIB_MODULES)
	@mkdir -p $(BUILD_DIR)
	$(HLC) build $(OPT) -o $(BIN)

test:
	$(HLC) test tests

check:
	$(HLC) check
	$(HLCHECK) .

check-hv:
	@command -v $(HVC) >/dev/null 2>&1 || { echo "hvc not found; skipping HV check"; exit 0; }
	$(HVC) check -I src src/tasks.hln --policy=strict
	$(HVC) check -I src src/transformer.hln --policy=strict
	$(HVC) check -I src src/channel.hln --policy=strict

demo: build
	./$(BIN) info
	./$(BIN) train --task addition --layers 2 --width 2 --dim 8 --passes 3 --steps 40 --seed 42

clean:
	rm -rf $(BUILD_DIR) .hl_cache
