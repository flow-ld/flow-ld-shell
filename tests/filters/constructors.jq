import "flow-ld" as fl;
[fl::constant(1), fl::identity, fl::get("x"), fl::error("e"), fl::sequence([]), fl::parallel([]; true),
 fl::let({x: fl::constant(1)}; fl::get("x")), fl::if_then_else(fl::identity; fl::constant(1); fl::constant(2)),
 fl::if_then(fl::identity; fl::constant(1)), fl::switch([{when: fl::identity, do: fl::identity}]),
 fl::try_catch(fl::identity; fl::identity), fl::for_each(fl::identity), fl::for_each(fl::identity; true; false),
 fl::loop(fl::identity; fl::identity), fl::shell("ls"), fl::shell("ls"; {format: "text"}), fl::fetch,
 fl::fetch("x.json"), fl::make_file, fl::make_file("out.txt"), fl::jq_ref("f.jq"), fl::jq_code("."),
 fl::exec, fl::exec_ref("f.json"), fl::exec_flow(fl::identity)]
