extends Node
## Liest den Ladefortschritt dicht an dicht, während der Generator-Thread schreibt.

var runner: Node


func run() -> void:
	var sum := 0
	for i in 12:
		var w := WorldGen.new(i + 1)
		var t := Thread.new()
		t.start(w.generate)
		while t.is_alive():
			for k in 3000:
				sum += (w.get_status() + str(k)).hash() & 1
			await get_tree().process_frame
		t.wait_to_finish()
	runner.check(sum > 0, "Ladefortschritt threadsicher lesbar")
