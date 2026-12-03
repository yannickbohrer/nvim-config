data class User(val name: String, val age: Int)

fun main() {
    val users = listOf(User("a", 1), User("b", 2))
    users.filter { it.age > 1 }.forEach { println(it.name) }
}
