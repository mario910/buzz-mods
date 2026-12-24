return Studio.tools.register {
    sources={{id="message", label="Text", kind="text", default="Hello"}},
    build=function(inputs)
        Studio.print(Studio.wasm("studio/upper.wasm", inputs.message))
    end
}
