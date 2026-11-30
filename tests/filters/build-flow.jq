# builds a flow with the library's constructors; its paths are made absolute
import "flow-ld" as fl;
fl::cascade([fl::fetch("../data/d.json"), fl::jq_ref("./get-x.jq"), fl::jq_code(". * 10")])
