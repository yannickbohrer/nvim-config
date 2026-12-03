interface Props {
  name: string;
}
export function Greeting({ name }: Props) {
  return <h1 className="title">Hello, {name}</h1>;
}
