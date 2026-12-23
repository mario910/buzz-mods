return Studio.tools.register {
    sources = {
        {id="input", label="TSV", kind="file"},
        {id="language", label="Language", kind="choice", options="pl|en|de|es|fr|it",default="pl"},
        {id="topic", label="Topic", kind="text"}
    },
    build = function(form)
        local data=Studio.file((assert(form.input,"Choose a TSV file")))
        local count=0
        for line in data:gmatch("[^\r\n]+") do
            local q,a,b,c,d,correct=line:match("^([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)\t([1-4])$")
            assert(q, "Invalid TSV row "..(count+1))
            Studio.question(q,{a,b,c,d},tonumber(correct),form.language or "pl",form.topic,
                {type="buzz.examples.timed",fields='{"seconds":15,"bonus":"single","hint":""}'})
            count=count+1
        end
        return tostring(count)
    end
}
