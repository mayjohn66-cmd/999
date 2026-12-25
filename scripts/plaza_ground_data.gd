extends RefCounted

# tools/build_walkmap.py가 구운 파일. 손으로 고치지 않는다.
const CELL := 0.25
const ORIGIN := Vector2(-26.0, -25.0)
const SIZE := Vector2i(208, 168)
const BYTES := 34944
const DATA := (
	"eNrt3dtuozAUBVD/AYraRup5QMzLvM3//94EE+M72GDs47C31DZtQrNywJeYpBUCQRAEQRAEychg57tUhqM56cx79AceVl51yznzbg8nnHD27MzYJKVfetj5Lpgc5+MBJ5xwwglnNedT31f4Ipxwxv" +
	"NMTWNnTu7tLK8/5vxZk3PRCJydOWXOO7MH4JpOffEJJ5xwwlnG6V873/efJXDmOCPXstvvnTvNo+KHsdMvcCdO2aJeItW4PqGeVzwvhvMKpzuAJgyzTJ1e+nEaTX8dYlFPOCs4/STNs98LFqycsV8I" +
	"522dV6x7l3fmva6gtDO5A4ATzhs6i6fGOliTwAknnLdxfql8rvOrST6gnr8yzJ1/ZaaJufOfDJxwwnnGuVjhTJ+EwAknnHDCCSeccMIJJ553wAnnJzl7WQfrZl2xo3XavU2x7n2r/V5/KoLzcXBe4Z" +
	"x287sZPs7Y3ZMMf6fIdJ5D7zuJ7LsdZyJLJ41uSOJ5Ocdg+DpppDWvb9k5STVtovehuhwIVznD25PbTNbWbDgDTb0np2jqpHHpfkwnBaDVnaGO5xWz//QfTEOnI7acLOq5Iq1s1lOUcia8EtZwEu05" +
	"6aJ6nnQ67Z18aH2n3uu6Rw84qXU9V6eeVe7Ws43TYfr9vO8cL3OGewHbaezfTefx8Sj5XSZRp1FOcpw+k+TMrqpz1M71a6CebjnfM9DqzrUNRZxqSmfWs5FzVsSdSviuJ7V0Lh+kneqHRv+6OuWl08" +
	"7E+bx9fLpOYTv1cdzAabb3kNNWLlWVj+3QfL6Uk4S13ycxheYoeqjNXA8p57SPz91UdY5Gv6MKeo3zcKJOAecppzCc4jLn1k02N1dOY62Qr9NiwlnMSSGn+RTU51dyuj98Lx+bTqP/5+NUS9oBJ6t6" +
	"GgO8cx7BXHpg6SSOTjV9d+fzC5STUw1KPTqplDP2lvWtPy49vyM82C856zaipPPgXxQOOEPnDeGEk7eTROSpHR+nXgdj1X/Gzm/On1mNmxsHIz+nsW7D1ammR6ydQk+LeTud89rbzNe1OSuw8ez+O7" +
	"+tjVNeMTTt/RImTlHJOfgnNtXyzcSpnkP8lXNp/We2c2gXOKs6By7pxXlo/yMIgiAIgtw4/wHiELJU")
